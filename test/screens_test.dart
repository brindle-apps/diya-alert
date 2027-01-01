import 'dart:convert';

import 'package:diya_alert/app_state.dart';
import 'package:diya_alert/data/store.dart';
import 'package:diya_alert/main.dart';
import 'package:diya_alert/models/station.dart';
import 'package:diya_alert/screens/alert_page.dart';
import 'package:diya_alert/screens/critical.dart';
import 'package:diya_alert/screens/detail.dart';
import 'package:diya_alert/screens/settings.dart';
import 'package:diya_alert/screens/setup.dart';
import 'package:diya_alert/theme.dart';
import 'package:diya_alert/widgets/common.dart';
import 'package:diya_alert/widgets/update_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One river at Major flood, one at Alert, one normal. Tests have no network, so the app
/// falls back to this saved bulletin.
String _bulletin({bool many = false}) {
  final now = DateTime.now();
  Map<String, Object> gauge(String river, String place, List<double> stages, List<double> levels) => {
    'key': place.toLowerCase(),
    'river': river,
    'station': place,
    'alert': stages[0],
    'minor': stages[1],
    'major': stages[2],
    'readings': [
      for (var i = 0; i < levels.length; i++)
        {'time': now.subtract(Duration(minutes: (levels.length - i) * 60)).toIso8601String(), 'level': levels[i]},
    ],
  };
  return jsonEncode({
    'issued': now.toIso8601String(),
    'stations': [
      if (many)
        for (var i = 1; i <= 5; i++) gauge('Gin Ganga', 'Extra$i', [2, 3, 4], [2.4, i.isOdd ? 2.5 : 3.5]),
      gauge('Kalu Ganga', 'Ratnapura', [5.2, 7.5, 9.5], [1.8, 1.8]),
      gauge('Kelani Ganga', 'Hanwella', [6.5, 7.5, 9], [6.4, 6.8]),
      gauge('Mahaweli Ganga', 'Peradeniya', [5, 7, 8.5], [8.3, 8.7]),
    ],
  });
}

const _warnings =
    '{"items":[{"title":"Flood Warning for Mahaweli River","date":"2026-12-28","time":"09:30",'
    '"pdf":"a","level":"red"},{"title":"Withdrawal - Flood Warning for Mee Oya","date":"2026-12-26","time":"16:00",'
    '"pdf":"b","level":""}]}';

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 4; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pump(const Duration(milliseconds: 400));
  }
}

Future<void> _start(
  WidgetTester t, {
  String? lang = 'en',
  bool dark = false,
  bool watching = true,
  bool many = false,
}) async {
  // A small phone with large text: the hardest layout.
  t.view.physicalSize = const Size(360, 640);
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = 1.3;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearAllTestValues);
  t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('dexterous.com/flutter/local_notifications'),
    (_) async => null,
  );
  SharedPreferences.setMockInitialValues({
    if (lang != null) 'lang': lang,
    if (watching)
      'watched': [
        'ratnapura',
        'hanwella',
        'peradeniya',
        if (many)
          for (var i = 1; i <= 5; i++) 'extra$i',
      ],
    'walkthrough_seen': true,
    'theme_mode': dark ? 'dark' : 'light',
    'bulletin_json': _bulletin(many: many),
    'warnings_cache': _warnings,
    'warned_ids': ['a', 'b'],
    'family_numbers': ['0771234567'],
    'quiet_on': true,
  });
  await t.runAsync(() async => app = AppState(await Store.open()));
  await t.pumpWidget(const DiyaApp());
  await _settle(t);
}

Future<void> _open(WidgetTester t, Widget page) async {
  navigatorKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => page));
  await _settle(t);
  await _scrollThrough(t);
  navigatorKey.currentState!.pop();
  await _settle(t);
}

/// Lists build only what is on screen, so scroll to lay out the rest.
Future<void> _scrollThrough(WidgetTester t) async {
  final lists = find.byType(Scrollable).hitTestable();
  if (lists.evaluate().isEmpty) return;
  for (var i = 0; i < 4; i++) {
    await t.drag(lists.first, const Offset(0, -500), warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(AndroidFlutterLocalNotificationsPlugin.registerWith);

  // A layout that does not fit throws in tests, so opening each screen is the check.
  for (final lang in ['en', 'si', 'ta']) {
    for (final dark in [false, true]) {
      testWidgets('every screen fits: $lang, ${dark ? 'dark' : 'light'}, large text', (t) async {
        await _start(t, lang: lang, dark: dark);
        await _scrollThrough(t);
        for (final tab in [1, 2, 3, 4]) {
          currentTab.value = tab;
          await _settle(t);
          await _scrollThrough(t);
        }
        currentTab.value = 0;
        await _settle(t);
        final st = (await t.runAsync(() async => app.repo.state((await app.repo.stations()).first)))!;
        await _open(t, DetailScreen(state: st));
        await _open(t, const SetupScreen());
        for (final section in SettingsSection.values) {
          await _open(t, SettingsScreen(section: section));
        }
        await _open(t, const CriticalScreen(deviceKey: 'peradeniya'));
        await _open(t, const AlertPage(status: FloodStatus.alert, deviceKey: 'hanwella'));
        await t.pumpWidget(const SizedBox());
      });
    }
    testWidgets('first run fits: $lang', (t) async {
      await _start(t, lang: lang, watching: false);
      expect(find.byType(SetupScreen), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('welcome fits', (t) async {
    await _start(t, lang: null, watching: false);
    expect(find.text('தமிழ்'), findsOneWidget);
    expect(find.text('Family safety'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a new version is offered on Home, but not during a flood', (t) async {
    const play = MethodChannel('de.ffuf.in_app_update/methods');
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      play,
      (_) async => {
        'updateAvailability': 2,
        'immediateAllowed': true,
        'flexibleAllowed': true,
        'availableVersionCode': 50,
        'installStatus': 0,
        'packageName': 'lk.diyaalert.diya_alert',
        'updatePriority': 0,
      },
    );
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(play, null));
    await _start(t);
    expect(find.byType(UpdateButton).hitTestable(), findsNothing); // Peradeniya is at Major flood
    await app.store.setWatched(['ratnapura']);
    currentTab.value = 1;
    await _settle(t);
    currentTab.value = 0;
    await _settle(t);
    expect(find.byType(UpdateButton).hitTestable(), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('DMC warnings are listed on their own tab, not on Home', (t) async {
    await _start(t);
    expect(find.textContaining('Flood Warning for'), findsNothing);
    await t.tap(find.byKey(const ValueKey('tile-warnings')));
    await _settle(t);
    expect(find.textContaining('Flood Warning for'), findsWidgets);
    currentTab.value = 0;
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('home has help in reach, and River levels lists the most serious river first', (t) async {
    await _start(t);
    double y(Finder f) => t.getTopLeft(f).dy;
    final help = y(find.byIcon(Icons.sos));
    expect(help, lessThan(844)); // docked, so on screen without scrolling
    currentTab.value = 1;
    await _settle(t);
    expect(y(find.text('Peradeniya')), lessThan(y(find.text('Hanwella'))));
    expect(y(find.text('Hanwella')), lessThan(y(find.text('Ratnapura'))));
    await t.pumpWidget(const SizedBox());
  });

  for (final lang in ['en', 'si', 'ta']) {
    testWidgets('home says when notifications are switched off: $lang', (t) async {
      await _start(t, lang: lang);
      expect(find.byIcon(Icons.notifications_off_outlined), findsNothing);
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('dexterous.com/flutter/local_notifications'),
        (c) async => c.method == 'areNotificationsEnabled' ? false : null,
      );
      currentTab.value = 1;
      await _settle(t);
      expect(find.byIcon(Icons.notifications_off_outlined), findsOneWidget);
      currentTab.value = 0;
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('with many rivers raised, the panel names the worst and counts the rest', (t) async {
    await _start(t, many: true);
    // 1 major (Peradeniya), 2 minor (even extras), 4 alert (odd extras and Hanwella).
    expect(find.text('Mahaweli Ganga · Peradeniya'), findsOneWidget);
    // A bell counts the six other raised rivers and lists them by name.
    expect(find.text('6'), findsOneWidget);
    await t.tap(find.byIcon(Icons.notifications_active_outlined).first);
    await _settle(t);
    expect(find.text('Other rivers to watch'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('the Settings menu fits one screen and opens its pages', (t) async {
    await _start(t);
    // A little taller than a phone, because the test font is much wider than the real one.
    t.view.physicalSize = const Size(390, 900);
    t.platformDispatcher.textScaleFactorTestValue = 1;
    currentTab.value = 4;
    await _settle(t);
    final scroll = t.state<ScrollableState>(find.byType(Scrollable).hitTestable().first);
    expect(scroll.position.maxScrollExtent, lessThan(1));
    // The numbers are private: the menu doesn't show them.
    expect(find.textContaining('0771234567'), findsNothing);
    await t.tap(find.text('Family phone numbers'));
    await _settle(t);
    expect(find.text('0771234567'), findsWidgets);
    await t.tap(find.byType(BackButton));
    await _settle(t);
    expect(find.text('Settings').hitTestable(), findsWidgets);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('adding a second family number asks who to call first', (t) async {
    await _start(t);
    t.platformDispatcher.textScaleFactorTestValue = 1;
    navigatorKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen(section: SettingsSection.family)));
    await _settle(t);
    await t.tap(find.text('Type a number'));
    await _settle(t);
    await t.enterText(find.byType(TextField), '0712223333');
    await t.tap(find.widgetWithText(TextButton, 'Add'));
    await _settle(t);
    expect(find.text('Who should we call first?'), findsOneWidget);
    await t.tap(find.widgetWithText(SimpleDialogOption, '0712223333'));
    await _settle(t);
    expect(app.store.familyNumbers, ['0712223333', '0771234567']);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('titles and cards share one left edge on every tab, in both modes', (t) async {
    for (final dark in [false, true]) {
      await _start(t, dark: dark);
      for (final tab in [0, 1, 2, 3, 4]) {
        currentTab.value = tab;
        await _settle(t);
        expect(t.getTopLeft(find.byType(PageTitle).hitTestable().first).dx, Dim.page, reason: 'title, tab $tab');
        for (final e in find.byType(AppCard).hitTestable().evaluate()) {
          final box = e.renderObject! as RenderBox;
          expect(box.localToGlobal(Offset.zero).dx, Dim.page, reason: 'card, tab $tab');
          expect(box.size.width, 360 - 2 * Dim.page, reason: 'card width, tab $tab');
        }
      }
      await t.pumpWidget(const SizedBox());
    }
  });

  test('colours are easy to read in light and dark', () {
    double contrast(Color a, Color b) {
      final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
      return x > y ? x / y : y / x;
    }

    addTearDown(() => Palette.dark = false);
    for (final dark in [false, true]) {
      Palette.dark = dark;
      final surfaces = [Palette.bg, Palette.card, Palette.raised];
      for (final bg in surfaces) {
        for (final fg in [Palette.text, Palette.muted, Palette.blue]) {
          expect(contrast(fg, bg), greaterThanOrEqualTo(4.5), reason: 'dark=$dark $fg on $bg');
        }
      }
      for (final bg in [Palette.action, Palette.sos, Palette.safe]) {
        expect(contrast(Colors.white, bg), greaterThanOrEqualTo(4.5), reason: 'dark=$dark white on $bg');
      }
      expect(contrast(Palette.blue, Palette.tint), greaterThanOrEqualTo(4.5), reason: 'dark=$dark tint');
      for (final st in FloodStatus.values.where((e) => e != FloodStatus.critical)) {
        expect(contrast(st.onChip, st.chip), greaterThanOrEqualTo(4.5), reason: 'dark=$dark $st chip');
        expect(contrast(st.ink, Palette.card), greaterThanOrEqualTo(4.5), reason: 'dark=$dark $st on card');
      }
    }
  });

  test('level bar marker sits in the block of the stage the river is at', () {
    const s = Station(
      deviceKey: 'k',
      location: 'R (P)',
      region: 'r',
      maxLevel: 12,
      levels: [AlertLevel(FloodStatus.alert, 5), AlertLevel(FloodStatus.minor, 7), AlertLevel(FloodStatus.major, 9)],
    );
    expect(LevelBar.position(s, -0.5), 0);
    expect(LevelBar.position(s, 2.5), closeTo(0.125, 1e-9));
    expect(LevelBar.position(s, 5), closeTo(0.25, 1e-9)); // exactly at a stage counts as reached
    expect(LevelBar.position(s, 8), closeTo(0.625, 1e-9));
    expect(LevelBar.position(s, 99), 1);
  });
}
