import 'dart:convert';
import 'dart:io';

import 'package:diya_alert/data/store.dart';
import 'package:diya_alert/data/warnings.dart';
import 'package:diya_alert/l10n/strings.dart';
import 'package:diya_alert/models/station.dart';
import 'package:diya_alert/services/alert_text.dart';
import 'package:diya_alert/services/monitor.dart';
import 'package:diya_alert/services/notifications.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

const _key = 'peradeniya'; // Alert 5, Minor 7, Major 8.5
final _calls = <MethodCall>[];

List<Map> _sent(String method) =>
    [for (final c in _calls) if (c.method == method) c.arguments as Map];
Map _android(Map n) => n['platformSpecifics'] as Map;
Map? _androidOrNull(Map n) => n['platformSpecifics'] as Map?;

/// Tests have no network, so the app reads this saved bulletin.
String _bulletin(double level) => jsonEncode({
      'issued': DateTime.now().toIso8601String(),
      'stations': [
        {
          'key': _key, 'river': 'Mahaweli Ganga', 'station': 'Peradeniya', //
          'alert': 5, 'minor': 7, 'major': 8.5,
          'readings': [
            {'time': DateTime.now().toIso8601String(), 'level': level}
          ],
        },
      ],
    });

String _warning(String title, String pdf, {String level = '', int hoursAgo = 1}) {
  final t = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30)).subtract(Duration(hours: hoursAgo));
  final iso = t.toIso8601String();
  return jsonEncode({'title': title, 'date': iso.substring(0, 10), 'time': iso.substring(11, 16), 'pdf': pdf, 'level': level});
}

Future<Store> _store({double level = 1, List<String> warnings = const [], Map<String, Object> more = const {}}) async {
  SharedPreferences.setMockInitialValues({
    'lang': 'en',
    'watched': [_key],
    'bulletin_json': _bulletin(level),
    'warnings_cache': '{"items":[${warnings.join(',')}]}',
    'warned_ids': <String>['old'],
    ...more,
  });
  return Store.open();
}

/// Quiet hours that are on right now, whatever the time.
Map<String, Object> get _night => {'quiet_on': true, 'quiet_from': DateTime.now().hour, 'quiet_to': (DateTime.now().hour + 2) % 24};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  AndroidFlutterLocalNotificationsPlugin.registerWith();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  setUp(() {
    _calls.clear();
    messenger.setMockMethodCallHandler(channel, (c) async {
      _calls.add(c);
      return null;
    });
  });

  OfficialWarning titled(String t) => OfficialWarning(t, null, 'x');

  test('official warnings are matched to rivers as the DMC words them', () {
    final w = titled('Flood Warning for Mahaweli River');
    expect(w.mentions(['mahaweli_ganga']), isTrue);
    expect(w.mentions(['maha_oya', 'kelani_ganga']), isFalse);
    expect(titled('Flood warning - Mahawali river basin').mentions(['mahaweli_ganga']), isTrue);
    expect(titled('Flood Warning for Gin Ganga and Kaluganga').riversNamed(['gin_ganga', 'kalu_ganga', 'nilwala_ganga']),
        ['gin_ganga', 'kalu_ganga']);
    expect(titled('Flood Warning for Kuda Oya').riversNamed(['kuda_oya', 'kuda_ganga']), ['kuda_oya']);
    expect(titled('Withdrawal of Flood warning').mentions(['mahaweli_ganga']), isFalse);
  });

  test('a red DMC warning for a watched river rings as an alarm and repeats', () async {
    await Monitor.run(await _store(warnings: [_warning('Flood Warning for Mahaweli River', 'a', level: 'red')]));
    final n = _sent('show').single;
    expect(n['title'], 'New official flood warning');
    expect(_android(n)['audioAttributesUsage'], AudioAttributesUsage.alarm.value);
    expect(_sent('periodicallyShow').single['id'], n['id']);
  });

  test('the first warning after installing on a quiet day is announced', () async {
    final store = await _store();
    await store.p.remove('warned_ids');
    await Monitor.run(store);
    await store.p.setString('warnings_cache', '{"items":[${_warning('Flood Warning for Mahaweli River', 'a')}]}');
    await Monitor.run(store);
    expect(_sent('show'), hasLength(1));
  });

  test('a withdrawn warning stops its alarm and is not announced as a new one', () async {
    await Monitor.run(await _store(warnings: [
      _warning('Withdrawal - Flood Warning for Mahaweli River', 'b'),
      _warning('Flood Warning for Mahaweli River', 'a', level: 'red', hoursAgo: 5),
    ]));
    expect(_sent('show').single['title'], 'Flood warning withdrawn');
    expect(_sent('periodicallyShow'), isEmpty);
    expect(_sent('cancel').map((c) => c['id']), contains('a'.hashCode & 0x7fffffff));
  });

  test('a major flood uses the alarm tone, shows on the lock screen and stays one notification', () async {
    await Monitor.run(await _store(level: 8.7));
    final n = _sent('show').single, a = _android(n);
    expect(a['channelId'], 'river_major_v2');
    expect(a['sound'], 'content://settings/system/alarm_alert');
    expect(a['visibility'], NotificationVisibility.public.index);
    expect(n['body'], startsWith('Move to higher ground now.\n8.70 m.'));
    expect(_sent('periodicallyShow').single['id'], n['id']);
  });

  test('each level has its own sign and picture, in every language, kept in the release build', () async {
    const drawables = 'android_icons/drawable-nodpi';
    for (final lang in ['en', 'si', 'ta']) {
      for (final (level, stage) in [(5.2, 'alert'), (7.2, 'minor'), (8.7, 'major')]) {
        _calls.clear();
        await Monitor.run(await _store(level: level, more: {'lang': lang}));
        final a = _android(_sent('show').single);
        final style = a['styleInformation'] as Map;
        expect(a['largeIcon'], 'notif_icon_$stage');
        expect(style['bigPicture'], 'notif_picture_${stage}_$lang');
        expect(style['summaryText'], startsWith('${level.toStringAsFixed(2)} m.'));
        expect(File('$drawables/${a['largeIcon']}.png').existsSync(), isTrue);
        expect(File('$drawables/${style['bigPicture']}.png').existsSync(), isTrue);
      }
    }
    final keep = File('android/app/src/main/res/raw/keep.xml').readAsStringSync();
    expect(keep, allOf(contains('@drawable/notif_icon_*'), contains('@drawable/notif_picture_*')));
  });

  test('a flood still rings, as text, if the phone cannot load the picture', () async {
    messenger.setMockMethodCallHandler(channel, (c) async {
      _calls.add(c);
      final style = c.arguments is Map ? (_androidOrNull(c.arguments as Map)?['styleInformation'] as Map?) : null;
      if (style?['bigPicture'] != null) throw PlatformException(code: 'invalid_big_picture');
      return null;
    });
    await Monitor.run(await _store(level: 8.7));
    final n = _sent('show').last;
    expect((_android(n)['styleInformation'] as Map)['bigText'], startsWith('Move to higher ground now.'));
    expect(_sent('periodicallyShow').single['id'], n['id']);
  });

  testWidgets('a test alert stops ringing by itself and stays to look at', (t) async {
    var open = true;
    messenger.setMockMethodCallHandler(channel, (c) async {
      _calls.add(c);
      if (c.method != 'getActiveNotifications') return null;
      return open ? [{'id': _sent('show').last['id']}] : <Map>[];
    });
    Future<void> press() => Notifier.flood(
        station: const Station(deviceKey: _key, location: 'Peradeniya', region: 'mahaweli_ganga', maxLevel: 10, levels: []),
        status: FloodStatus.major, title: 'TEST', body: 'b', pictureLine: 'b', lang: 'en', test: true);
    await press();
    final ringing = _sent('show').single;
    expect(_android(ringing)['additionalFlags'], [4]);
    expect(_android(ringing)['timeoutAfter'], greaterThan(Notifier.testRing.inMilliseconds));
    await t.pump(Notifier.testRing);
    await t.pump();
    expect(_sent('cancel').single['id'], ringing['id']);
    final quiet = _sent('show').last;
    expect(_android(quiet)['silent'], isTrue);
    expect(_android(quiet)['additionalFlags'], isNull);
    expect(_sent('periodicallyShow'), isEmpty);
    // Opened while ringing: it does not come back.
    _calls.clear();
    await press();
    open = false;
    await t.pump(Notifier.testRing);
    await t.pump();
    expect(_sent('show'), hasLength(1));
  });

  test('an all-clear at night stops the alarm without sound, and the next rise rings again', () async {
    final store = await _store(level: 1, more: {'notified_$_key': FloodStatus.minor.index, ..._night});
    await Monitor.run(store);
    expect(_sent('cancel'), isNotEmpty);
    expect(_android(_sent('show').single)['silent'], isTrue);
    _calls.clear();
    await store.cacheBody(_bulletin(7.2));
    await Monitor.run(store);
    expect(_android(_sent('show').single)['channelId'], 'river_minor_v2');
  });

  test('opening the app does not ring again for what the background check announced', () async {
    final store = await _store(level: 7.2);
    // Another isolate wrote this: it is on disk but not in this copy.
    await SharedPreferencesStorePlatform.instance.setValue('Int', 'flutter.notified_$_key', FloodStatus.minor.index);
    await Monitor.run(store);
    expect(_sent('show'), isEmpty);
  });

  test('falls back to the launcher icon if the status bar icon is missing', () async {
    messenger.setMockMethodCallHandler(channel, (c) async {
      _calls.add(c);
      if (c.method == 'initialize' && (c.arguments as Map)['defaultIcon'] == 'ic_stat_flood') {
        throw PlatformException(code: 'invalid_icon');
      }
      return c.method == 'initialize' ? true : null;
    });
    await Notifier.init();
    expect(_sent('initialize').last['defaultIcon'], '@mipmap/ic_launcher');
    expect(_sent('createNotificationChannel').map((c) => c['id']), containsAll(['river_minor_v2', 'river_major_v2']));
  });

  test('alert text: what to do, the level, what comes next, and the time of the reading', () {
    const station = Station(deviceKey: 'k', location: 'Kalu Ganga (Ratnapura)', region: 'kalu_ganga', maxLevel: 12, levels: [
      AlertLevel(FloodStatus.alert, 5.2),
      AlertLevel(FloodStatus.minor, 7.5),
      AlertLevel(FloodStatus.major, 9.5),
    ]);
    final at = DateTime.utc(2026, 12, 31, 3, 30); // 09:00 in Sri Lanka
    final st = StationState(station, [Reading(at.subtract(const Duration(hours: 1)), 7.2), Reading(at, 7.7)]);
    String body(Duration later) => floodBody(st, const S('en'), now: at.add(later));
    expect(
        body(const Duration(hours: 1)),
        'Prepare to leave. Move valuables up and pack documents, medicine and water.\n'
        '7.70 m. Rising 0.5 m/hr.\nMajor flood (9.5 m) in about 3 h.\nUpdated 09:00');
    expect(body(const Duration(hours: 8)), isNot(contains('in about'))); // too old to estimate from
    expect(body(const Duration(hours: 20)), endsWith('Updated 2026-12-31 09:00'));
  });
}
