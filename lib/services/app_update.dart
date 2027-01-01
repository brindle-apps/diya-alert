import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:play_version/play_version.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../data/store.dart';
import '../l10n/strings.dart';
import '../models/station.dart';
import 'notifications.dart';

enum UpdateStage { none, available, downloading, ready }

/// Asks Google Play whether a newer version is out, and downloads it when the person agrees.
/// Works only in copies installed from Google Play; anywhere else it stays at [UpdateStage.none].
class AppUpdate {
  final stage = ValueNotifier<UpdateStage>(UpdateStage.none);
  StreamSubscription<InstallStatus>? _progress;
  AppUpdateInfo? _info;
  bool _busy = false; // Play's own download is under way
  Future<void>? _checking;

  Future<void> check() => _checking ??= _check().whenComplete(() => _checking = null);

  Future<void> _check() async {
    if (_busy || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final info = _info = await InAppUpdate.checkForUpdate();
      stage.value = switch (info.installStatus) {
        InstallStatus.downloaded => UpdateStage.ready,
        InstallStatus.pending || InstallStatus.downloading || InstallStatus.installing => UpdateStage.downloading,
        _ when info.updateAvailability == UpdateAvailability.updateAvailable => UpdateStage.available,
        _ => UpdateStage.none,
      };
    } catch (_) {
      // Not installed from Play, or no connection: say nothing. A finished download stays offered.
      _info = null;
      if (stage.value != UpdateStage.ready) stage.value = UpdateStage.none;
    }
  }

  /// The "Update available" notification was tapped: go straight to Play's own question.
  Future<void> open() async {
    await check();
    switch (stage.value) {
      case UpdateStage.ready:
        restart();
      case UpdateStage.downloading:
        break; // Home shows the progress
      case UpdateStage.available:
        await startOrOpenStore();
      case UpdateStage.none:
        if (_info == null) await startOrOpenStore(); // Play gave no answer; otherwise already updated
    }
  }

  Future<void> startOrOpenStore() async {
    if (!await start()) await launchUrl(Uri.parse(kAppLink), mode: LaunchMode.externalApplication);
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
          finish(UpdateStage.available);
        case AppUpdateResult.inAppUpdateFailed:
          finish(UpdateStage.available, ok: false);
      }
    }, onError: (_) => finish(UpdateStage.available, ok: false));
    final ok = await done.future;
    await _progress?.cancel();
    _busy = false;
    return ok;
  }

  /// Closes the app, installs the downloaded version and opens it again.
  void restart() => InAppUpdate.completeFlexibleUpdate().catchError((_) {});

  void dispose() => _progress?.cancel();
}

/// Tells the person once about each new version, from the background check.
/// Only in the daytime, outside quiet hours, and never while a watched river is at a flood stage.
Future<void> notifyNewVersion(Store store, {DateTime? now}) async {
  const checkedKey = 'update_checked', toldKey = 'update_notified';
  if (defaultTargetPlatform != TargetPlatform.android) return;
  final t = now ?? DateTime.now();
  if (t.hour < 8 || t.hour >= 20 || store.inQuietHours(t)) return;
  if (store.watched.any((k) => store.lastNotified(k) != FloodStatus.normal)) return;
  final last = DateTime.tryParse(store.p.getString(checkedKey) ?? '');
  if (last != null && t.difference(last).abs() < const Duration(hours: 6)) return;
  if (!await Notifier.enabled()) return;
  final int version;
  try {
    version = await newerPlayVersion();
  } catch (_) {
    return; // not installed from Play, or Play could not be reached: ask again next time
  }
  await store.p.setString(checkedKey, t.toIso8601String());
  if (version == 0) return Notifier.clearUpdate();
  if (version <= (store.p.getInt(toldKey) ?? 0)) return;
  final s = S(store.language ?? 'en');
  await Notifier.update(title: s.t('updNotifTitle'), body: s.t('updNotifBody'));
  await store.p.setInt(toldKey, version);
}
