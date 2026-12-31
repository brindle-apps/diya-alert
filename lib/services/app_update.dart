import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_update/in_app_update.dart';

import '../data/store.dart';

enum UpdateStage { none, available, downloading, ready }

/// Asks Google Play whether a newer version is out, and downloads it when the person agrees.
/// Works only in copies installed from Google Play; anywhere else it stays at [UpdateStage.none].
class AppUpdate {
  AppUpdate(this._store);

  /// After "Not now" the same version is not offered again for this long.
  static const snooze = Duration(days: 3);

  final Store _store;
  final stage = ValueNotifier<UpdateStage>(UpdateStage.none);
  StreamSubscription<InstallStatus>? _progress;
  AppUpdateInfo? _info;
  bool _busy = false; // a check, or Play's own download, is under way

  Future<void> check() async {
    if (_busy || defaultTargetPlatform != TargetPlatform.android) return;
    _busy = true;
    try {
      final info = _info = await InAppUpdate.checkForUpdate();
      stage.value = switch (info.installStatus) {
        InstallStatus.downloaded => UpdateStage.ready,
        InstallStatus.pending || InstallStatus.downloading || InstallStatus.installing => UpdateStage.downloading,
        _ when info.updateAvailability == UpdateAvailability.updateAvailable &&
              !_store.updateSnoozed(info.availableVersionCode ?? 0, snooze) =>
          UpdateStage.available,
        _ => UpdateStage.none,
      };
    } catch (_) {
      // Not installed from Play, or no connection: say nothing. A finished download stays offered.
      if (stage.value != UpdateStage.ready) stage.value = UpdateStage.none;
    } finally {
      _busy = false;
    }
  }

  /// Play asks the person to confirm, then downloads while the app stays usable.
  /// Returns false when Play could not start or finish it, so the caller can open the store page.
  Future<bool> start() async {
    if (_busy) return true;
    if (!(_info?.flexibleUpdateAllowed ?? false)) return false;
    _busy = true;
    final done = Completer<bool>();
    void finish(UpdateStage s, {bool ok = true}) {
      if (done.isCompleted) return;
      stage.value = s;
      done.complete(ok);
    }

    // Play reports a download stopped from its own notification only here.
    _progress = InAppUpdate.installUpdateListener.listen((s) {
      if (done.isCompleted) return;
      switch (s) {
        case InstallStatus.pending || InstallStatus.downloading:
          stage.value = UpdateStage.downloading;
        case InstallStatus.downloaded:
          finish(UpdateStage.ready);
        case InstallStatus.canceled:
          finish(UpdateStage.available);
        case InstallStatus.failed:
          finish(UpdateStage.available, ok: false);
        default:
          break;
      }
    }, onError: (_) {});
    InAppUpdate.startFlexibleUpdate().then((r) {
      switch (r) {
        case AppUpdateResult.success:
          finish(UpdateStage.ready);
        case AppUpdateResult.userDeniedUpdate:
          unawaited(later());
          finish(UpdateStage.none);
        case AppUpdateResult.inAppUpdateFailed:
          finish(UpdateStage.available, ok: false);
      }
    }, onError: (_) => finish(UpdateStage.available, ok: false));
    final ok = await done.future;
    await _progress?.cancel();
    _busy = false;
    return ok;
  }

  /// "Not now".
  Future<void> later() async {
    stage.value = UpdateStage.none;
    await _store.snoozeUpdate(_info?.availableVersionCode ?? 0);
  }

  /// Closes the app, installs the downloaded version and opens it again.
  void restart() => InAppUpdate.completeFlexibleUpdate().catchError((_) {});

  void dispose() => _progress?.cancel();
}
