import 'package:diya_alert/l10n/strings.dart';
import 'package:diya_alert/models/station.dart';
import 'package:diya_alert/services/home_widget.dart';
import 'package:diya_alert/data/store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 9:00 AM on 1 January, with spaces that don't break.
const _time = 'Fri\u00A01\u00A0Jan,\u00A09:00\u00A0AM';

StationState _river(String name, double? level, DateTime at) => StationState(
      Station(deviceKey: name, location: name, region: name, maxLevel: 12, levels: const [
        AlertLevel(FloodStatus.alert, 5),
        AlertLevel(FloodStatus.minor, 7),
        AlertLevel(FloodStatus.major, 8.5),
      ]),
      [if (level != null) Reading(at, level)],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final at = DateTime.utc(2027, 1, 1, 3, 30); // 9:00 AM in Sri Lanka
  const en = S('en');
  final kalu = _river('Kalu Ganga (Ratnapura)', 1.8, at);
  final mahaweli = _river('Mahaweli Ganga (Peradeniya)', 8.7, at);
  final kelani = _river('Kelani Ganga (Hanwella)', 5.1, at);

  test('safe: says so, with the time and what to show once the reading is old', () {
    final c = WidgetContent.from([kalu], en);
    expect((c.state, c.title, c.sub), ('normal', 'All rivers safe', 'Updated $_time'));
    expect(c.readAt, at);
    expect((c.oldTitle, c.oldSub), ('Last readings', '$_time\nAll rivers safe'));
  });

  test('flood: names the most serious river, in the chosen language', () {
    final c = WidgetContent.from([kalu, kelani, mahaweli], en);
    expect((c.state, c.title, c.sub), ('major', 'Major flood', 'Mahaweli Ganga, Peradeniya\n$_time'));
    expect(WidgetContent.from([mahaweli], const S('si')).sub, startsWith('මහවැලි ගඟ, පේරාදෙණිය'));
    expect(WidgetContent.from([mahaweli], const S('ta')).title, 'பெரு வெள்ளம்');
  });

  test('a river without a reading is never called safe, and never hides a flood', () {
    final none = _river('Gin Ganga (Baddegama)', null, at);
    expect(WidgetContent.from([kalu, none], en).state, 'nodata');
    expect(WidgetContent.from([none], en).state, 'nodata');
    expect(WidgetContent.from(const [], en).state, 'nodata');
    expect(WidgetContent.from([none, mahaweli], en).state, 'major');
  });

  test('no river chosen, and demo readings', () {
    expect(WidgetContent.from(const [], en, chosen: false).state, 'setup');
    final demo = WidgetContent.from([kalu], en, demo: true);
    expect((demo.sub, demo.readAt), ('Demo data', null));
  });

  test('sends everything FloodWidget.kt reads, then redraws it', () async {
    const channel = MethodChannel('home_widget');
    final calls = <MethodCall>[];
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (c) async {
      calls.add(c);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    SharedPreferences.setMockInitialValues({
      'watched': ['Kalu Ganga (Ratnapura)'],
      'theme_mode': 'dark',
    });
    await updateHomeWidget(await Store.open(), states: [kalu]);
    final saved = {
      for (final c in calls.where((c) => c.method == 'saveWidgetData')) c.arguments['id']: c.arguments['data'],
    };
    expect(saved, {
      'state': 'normal',
      'title': 'All rivers safe',
      'sub': 'Updated $_time',
      'old_title': 'Last readings',
      'old_sub': '$_time\nAll rivers safe',
      'read_at': '${at.millisecondsSinceEpoch}',
      'theme': 'dark',
    });
    expect(calls.last.method, 'updateWidget');
    expect(calls.last.arguments['qualifiedAndroidName'], 'lk.diyaalert.diya_alert.FloodWidget');
  });
}
