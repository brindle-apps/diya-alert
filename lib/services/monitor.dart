import 'dart:ui';

import 'package:workmanager/workmanager.dart';

import '../data/repository.dart';
import '../data/store.dart';
import '../l10n/strings.dart';
import '../l10n/place_names.dart';
import '../models/station.dart';
import '../data/warnings.dart';
import 'alert_text.dart';
import 'app_update.dart';
import 'home_widget.dart';
import 'notifications.dart';

/// Checks every watched river and sends the right kind of alert.
///
/// Rules:
/// * A stage is announced once, when the river first reaches it (escalation).
/// * Major and Critical repeat on every check while the river stays there.
/// * Alert and Minor can be switched off by the user; Major and Critical cannot.
/// * When the river drops a stage, one quiet update is sent.
/// * Early warning: quiet note when a river below Alert rises fast toward it.
class Monitor {
  static const taskName = 'river-check';
  static const fastRise = 0.3; // metres per hour

  static Future<List<StationState>> run(Store store, {Repository? repo}) async {
    // The background check runs separately and saves what it has already announced. Read that first,
    // or opening the app would ring again for an alert the person has just seen.
    await store.p.reload();
    final r = repo ?? Repository(store);
    final s = S(store.language ?? 'en');
    final states = await r.watchedStates();
    await updateHomeWidget(store, states: states);

    // New official DMC warning that names a watched river: tell the person once.
    try {
      final rivers = states.map((e) => e.station.region).toList();
      final seenKey = 'warned_ids';
      final seen = store.p.getStringList(seenKey) ?? <String>[];
      final all = await WarningsApi.load(store);
      final fresh = all
          .where((w) => !seen.contains(w.id) && (w.time == null || DateTime.now().difference(w.time!).inHours < 36))
          .toList();
      if (!store.p.containsKey(seenKey)) {
        // First run on this phone: remember what exists without announcing old warnings. Saved even
        // when there are none, so that the next one is announced.
        await store.p.setStringList(seenKey, fresh.map((w) => w.id).toList());
      } else {
        final done = <String>[];
        for (final w in fresh) {
          done.add(w.id);
          final mine = w.riversNamed(rivers).toSet();
          if (mine.isEmpty) continue;
          // The list is newest first, so what comes before this one was published after it.
          final newer = all.take(all.indexOf(w));
          if (newer.any((n) => n.ended && n.riversNamed(mine).isNotEmpty)) continue;
          if (w.ended) {
            // Stop any alarm for the warning that has ended, then say so once, quietly.
            await Notifier.acknowledgeWarnings(
                all.skip(all.indexOf(w)).where((o) => o.riversNamed(mine).isNotEmpty).map((o) => o.id));
            await Notifier.warningEnded(
                id: w.id,
                title: s.t('warnEnded'),
                body: s.f('warnNotifBody', {'t': w.title}),
                silent: store.inQuietHours());
          } else {
            // Official warnings are never held back at night.
            await Notifier.warning(id: w.id, title: s.t('warnNotif'), body: s.f('warnNotifBody', {'t': w.title}), rank: w.rank);
          }
        }
        if (done.isNotEmpty) await store.p.setStringList(seenKey, [...seen, ...done]);
      }
    } catch (_) {}

    for (final st in states) {
      final level = st.level;
      if (level == null) continue;
      final station = st.station;
      final now = st.status;
      final last = store.lastNotified(station.deviceKey);
      final where = '${localRiver(station.river, s.lang)} · ${localPlace(station.place, s.lang)}';
      final lv = '${level.toStringAsFixed(2)} m';
      final rate = st.ratePerHour;

      // Safety check: while a river stays at Major or above, ask "are you safe?" every 30 minutes
      // until the person answers "I'm safe".
      final fKey = 'followup_time_${station.deviceKey}';
      if (now.rank >= FloodStatus.major.rank) {
        final safe = store.p.getString('safe_${station.deviceKey}') != null;
        final lastF = DateTime.tryParse(store.p.getString(fKey) ?? '') ??
            DateTime.tryParse(store.p.getString('major_since_${station.deviceKey}') ?? '');
        if (lastF == null) {
          await store.p.setString('major_since_${station.deviceKey}', DateTime.now().toIso8601String());
        } else if (!safe && DateTime.now().difference(lastF).inMinutes >= 30) {
          await Notifier.followUp(
            station: station,
            title: '${s.t('areYouSafe')} · $where',
            body: s.t('followBody'),
            safe: s.t('imSafeBtn'),
            help: s.t('needHelp'),
          );
          await store.p.setString(fKey, DateTime.now().toIso8601String());
        }
      } else {
        for (final k in ['safe_', 'followup_time_', 'major_since_']) {
          await store.p.remove('$k${station.deviceKey}');
        }
      }
      // Quiet hours only silence low-importance notes (early warnings, all-clear). Alert, Minor,
      // Major and every official warning always come through, day or night. An all-clear is still
      // shown at night, without sound: it also stops the alarm, and the next rise rings again.
      final quiet = store.inQuietHours() && now.rank < FloodStatus.alert.rank;
      final seen = store.p.getString('ack_${station.deviceKey}') == now.name;
      if (now.rank > last.rank || (now == last && now.rank >= FloodStatus.major.rank && !seen)) {
        final allowed = switch (now) {
          FloodStatus.alert => store.notifyAlert,
          FloodStatus.minor => store.notifyMinor,
          _ => true,
        };
        if (allowed) {
          final body = floodBody(st, s);
          await Notifier.flood(
            station: station,
            status: now,
            title: '${s.status(now)} · $where',
            body: body,
            pictureLine: pictureLine(body),
            lang: s.lang,
          );
        }
        await store.setLastNotified(station.deviceKey, now);
        await store.p.remove('ack_${station.deviceKey}'); // new stage: needs a new acknowledgement
        await store.p.remove('early_${station.deviceKey}');
      } else if (now.rank < last.rank) {
        await store.setLastNotified(station.deviceKey, now);
        await Notifier.info(
          station: station,
          title: '${s.status(now)} · $where',
          body: now == FloodStatus.normal
              ? s.f('backNormal', {'lv': lv})
              : '${s.f('goingDown', {'lv': lv})}${s.action(now)}',
          silent: quiet,
        );
      } else if (now == FloodStatus.normal && store.earlyWarning && !quiet) {
        final alert = station.levelFor(FloodStatus.alert)?.value;
        final key = 'early_${station.deviceKey}';
        final rising = rate != null && rate >= fastRise;
        if (alert != null && rising && level >= alert * 0.7 && !(store.p.getBool(key) ?? false)) {
          final hrs = st.hoursToNext();
          await Notifier.info(
            station: station,
            title: '${s.t('risingFastTitle')} · $where',
            body: s.f('risingFastBody', {'lv': lv, 'r': rate.toStringAsFixed(1)}) +
                (hrs != null ? s.f('couldReach', {'h': '${hrs.ceil()}'}) : ''),
          );
          await store.p.setBool(key, true);
        } else if (!rising) {
          await store.p.remove(key);
        }
      }
    }
    return states;
  }

  /// Every 15 minutes (Android's minimum). iOS runs it when the system allows,
  /// which is not reliable enough on its own: see README, "Server push".
  static Future<void> schedule() async {
    await Workmanager().initialize(callbackDispatcher);
    await Workmanager().registerPeriodicTask(
      taskName,
      taskName,
      frequency: const Duration(minutes: 15),
      constraints: Constraints(networkType: NetworkType.connected),
    );
  }
}

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, input) async {
    DartPluginRegistrant.ensureInitialized();
    try {
      await Notifier.init();
      final store = await Store.open();
      if (store.watched.isEmpty) return true;
      try {
        await Monitor.run(store);
      } finally {
        // Also when the readings cannot be read: a new version may be the fix for that.
        await notifyNewVersion(store).catchError((_) {});
      }
      return true;
    } catch (_) {
      return false; // Workmanager retries later
    }
  });
}
