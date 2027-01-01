import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import '../data/repository.dart';
import '../data/store.dart';
import '../l10n/place_names.dart';
import '../l10n/strings.dart';
import '../models/station.dart';

/// What the Android home screen widget shows. All words are chosen here, so they come from the same
/// translation table as the app; FloodWidget.kt only picks the picture and colours and draws them.
class WidgetContent {
  /// A [FloodStatus] name, 'nodata' (no reading to go on) or 'setup' (no river chosen yet).
  final String state;
  final String title;
  final String sub;

  /// When the reading was taken. FloodWidget.kt compares it with the clock each time it draws, so a
  /// "safe" that has become old stops looking current even if the background check has stopped running.
  final DateTime? readAt;

  /// Shown instead of [title] and [sub] when a safe reading has become old: the DMC often publishes
  /// nothing for many hours, and the last known reading is still worth seeing, with its time.
  final String oldTitle;
  final String oldSub;

  const WidgetContent(this.state, this.title, this.sub, {this.readAt, this.oldTitle = '', this.oldSub = ''});

  factory WidgetContent.from(List<StationState> states, S s, {bool chosen = true, bool demo = false}) {
    if (!chosen) return WidgetContent('setup', s.t('appName'), s.t('pickRiverFirst'));

    StationState? worst;
    DateTime? newest;
    for (final st in states) {
      final at = st.latest?.time;
      if (at == null) continue;
      if (worst == null || st.status.rank > worst.status.rank) worst = st;
      if (newest == null || at.isAfter(newest)) newest = at;
    }
    // Kept on one line, so a narrow widget never splits the date.
    String time(DateTime at) => formatReadingTime(at).replaceAll(' ', '\u00A0');
    String updated(DateTime at) => demo ? s.t('demo') : '${s.t('updated')} ${time(at)}';

    if (worst != null && worst.status != FloodStatus.normal) {
      final at = worst.latest!.time;
      final where = '${localRiver(worst.station.river, s.lang)}, ${localPlace(worst.station.place, s.lang)}';
      return WidgetContent(worst.status.name, s.status(worst.status), '$where\n${demo ? s.t('demo') : time(at)}',
          readAt: demo ? null : at);
    }
    // "All rivers safe" is only said when every chosen river has a reading.
    if (newest == null || states.any((e) => e.latest == null)) {
      return WidgetContent('nodata', s.t('noData'), newest == null ? '' : updated(newest));
    }
    return WidgetContent(FloodStatus.normal.name, s.t('safeShort'), updated(newest),
        readAt: demo ? null : newest,
        oldTitle: s.t('lastReadings'),
        // The time comes first: on a small widget the end can be cut, and an old "safe" needs its time.
        oldSub: '${time(newest)}\n${s.t('safeShort')}');
  }
}

/// Sends the current state to the home screen widget. Never throws: the widget is an extra, and a
/// problem with it must not stop an alert.
Future<void> updateHomeWidget(Store store, {List<StationState>? states, Repository? repo}) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  try {
    final chosen = store.watched;
    final now = states ?? (chosen.isEmpty ? const <StationState>[] : await (repo ?? Repository(store)).watchedStates());
    final c = WidgetContent.from(now, S(store.language ?? 'en'), chosen: chosen.isNotEmpty, demo: store.demoMode);
    await Future.wait([
      HomeWidget.saveWidgetData<String>('state', c.state),
      HomeWidget.saveWidgetData<String>('title', c.title),
      HomeWidget.saveWidgetData<String>('sub', c.sub),
      HomeWidget.saveWidgetData<String>('old_title', c.oldTitle),
      HomeWidget.saveWidgetData<String>('old_sub', c.oldSub),
      // As text: a whole number changes type between Dart and Android with its size.
      HomeWidget.saveWidgetData<String>('read_at', '${c.readAt?.millisecondsSinceEpoch ?? ''}'),
      HomeWidget.saveWidgetData<String>('theme', store.themeMode),
    ]);
    await HomeWidget.updateWidget(qualifiedAndroidName: 'lk.diyaalert.diya_alert.FloodWidget');
  } catch (e) {
    debugPrint('Home screen widget not updated: $e');
  }
}
