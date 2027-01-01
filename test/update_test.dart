import 'dart:async';

import 'package:diya_alert/app_state.dart';
import 'package:diya_alert/data/store.dart';
import 'package:diya_alert/main.dart' show openFromNotification;
import 'package:diya_alert/models/station.dart';
import 'package:diya_alert/services/app_update.dart';
import 'package:diya_alert/widgets/update_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _play = MethodChannel('de.ffuf.in_app_update/methods');
const _events = MethodChannel('de.ffuf.in_app_update/stateEvents');

/// What Google Play answers. 1 = no update, 2 = update available; status 11 = downloaded.
Map<String, Object?> _answer({int availability = 2, int status = 0, int version = 50, bool allowed = true}) => {
      'updateAvailability': availability,
      'immediateAllowed': true,
      'immediateAllowedPreconditions': <int>[],
      'flexibleAllowed': allowed,
      'flexibleAllowedPreconditions': <int>[],
      'availableVersionCode': version,
      'installStatus': status,
      'packageName': 'lk.diyaalert.diya_alert',
      'clientVersionStalenessDays': 1,
      'updatePriority': 0,
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late AppUpdate update;

  void play(Object? Function(String method) answer) {
    messenger.setMockMethodCallHandler(_play, (c) async => answer(c.method));
    messenger.setMockMethodCallHandler(_events, (_) async => null);
  }

  /// A download status sent by Play while an update runs.
  Future<void> status(int s) => messenger.handlePlatformMessage(
      _events.name, const StandardMethodCodec().encodeSuccessEnvelope(s), (_) {});

  setUp(() async {
    SharedPreferences.setMockInitialValues({'lang': 'en'});
    app = AppState(await Store.open());
    update = AppUpdate();
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(_play, null);
    messenger.setMockMethodCallHandler(_events, null);
  });

  test('stays quiet with no update, or when not installed from Play', () async {
    play((_) => _answer(availability: 1));
    await update.check();
    expect(update.stage.value, UpdateStage.none);
    play((_) => throw PlatformException(code: 'TASK_FAILURE'));
    await update.check();
    expect(update.stage.value, UpdateStage.none);
  });

  test('offers a newer version', () async {
    play((_) => _answer());
    await update.check();
    expect(update.stage.value, UpdateStage.available);
  });

  test('a download finished earlier is offered again after reopening', () async {
    play((_) => _answer(availability: 3, status: 11));
    await update.check();
    expect(update.stage.value, UpdateStage.ready);
  });

  test('declining on the Play dialog keeps the button', () async {
    play((m) => m == 'checkForUpdate' ? _answer() : throw PlatformException(code: 'USER_DENIED_UPDATE'));
    await update.check();
    expect(await update.start(), isTrue);
    expect(update.stage.value, UpdateStage.available);
  });

  test('a failed or refused update asks for the store page', () async {
    play((m) => m == 'checkForUpdate' ? _answer() : throw PlatformException(code: 'IN_APP_UPDATE_FAILED'));
    await update.check();
    expect(await update.start(), isFalse);
    expect(update.stage.value, UpdateStage.available);
    play((_) => _answer(allowed: false));
    await update.check();
    expect(await update.start(), isFalse);
  });

  test('a download cancelled part way can be started again', () async {
    // Play never answers the start call in this case; only the status says so.
    messenger.setMockMethodCallHandler(_events, (_) async => null);
    messenger.setMockMethodCallHandler(
        _play, (c) => c.method == 'checkForUpdate' ? Future.value(_answer()) : Completer<Object?>().future);
    await update.check();
    final result = update.start();
    await pumpEventQueue();
    await status(2);
    expect(update.stage.value, UpdateStage.downloading);
    await status(6);
    expect(await result, isTrue);
    expect(update.stage.value, UpdateStage.available);
  });

  group('notification', () {
    const notif = MethodChannel('dexterous.com/flutter/local_notifications');
    const version = MethodChannel('lk.diyaalert/play_version');
    final calls = <MethodCall>[];
    var asked = 0;
    late Object? Function() newer;
    var allowed = true;
    final noon = DateTime(2027, 1, 1, 12);
    List<Map> shown() => [for (final c in calls) if (c.method == 'show') c.arguments as Map];

    setUp(() {
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      calls.clear();
      asked = 0;
      allowed = true;
      newer = () => 80;
      messenger.setMockMethodCallHandler(version, (_) async {
        asked++;
        return newer();
      });
      messenger.setMockMethodCallHandler(notif, (c) async {
        calls.add(c);
        return c.method == 'areNotificationsEnabled' ? allowed : null;
      });
    });
    tearDown(() {
      messenger.setMockMethodCallHandler(version, null);
      messenger.setMockMethodCallHandler(notif, null);
    });

    test('comes once per new version, as an ordinary one in the chosen language', () async {
      for (final (i, lang) in ['en', 'si', 'ta'].indexed) {
        await app.store.setLanguage(lang);
        newer = () => 80 + i;
        for (var day = 0; day < 3; day++) {
          await notifyNewVersion(app.store, now: noon.add(Duration(days: 10 * i + day)));
        }
        expect(shown(), hasLength(i + 1));
        expect(shown().last['title'], app.s.t('updNotifTitle'));
        expect(shown().last['body'], app.s.t('updNotifBody'));
        final android = shown().last['platformSpecifics'] as Map;
        expect(android['channelId'], 'app_update');
        expect(android['importance'], Importance.defaultImportance.value);
        expect(android['ongoing'], isFalse);
        expect(android['additionalFlags'], isNull);
      }
      expect({for (final n in shown()) n['title']}, hasLength(3)); // three languages, no fallback
      expect(calls.where((c) => c.method == 'periodicallyShow'), isEmpty);
    });

    test('waits for daytime, the end of quiet hours and of a flood', () async {
      await notifyNewVersion(app.store, now: DateTime(2027, 1, 1, 7, 59));
      await notifyNewVersion(app.store, now: DateTime(2027, 1, 1, 20));
      await app.store.setQuietOn(true);
      await app.store.setQuiet(11, 13);
      await notifyNewVersion(app.store, now: noon);
      await app.store.setQuietOn(false);
      await app.store.setWatched(['peradeniya']);
      await app.store.setLastNotified('peradeniya', FloodStatus.alert);
      await notifyNewVersion(app.store, now: noon);
      expect(asked, 0);
      await app.store.setLastNotified('peradeniya', FloodStatus.normal);
      await notifyNewVersion(app.store, now: noon);
      expect(shown(), hasLength(1));
    });

    test('asks again after a failure or blocked notifications, and every 6 hours otherwise', () async {
      newer = () => throw PlatformException(code: 'PLAY');
      await notifyNewVersion(app.store, now: noon);
      newer = () => 0;
      allowed = false;
      await notifyNewVersion(app.store, now: noon);
      expect(asked, 1);
      allowed = true;
      await notifyNewVersion(app.store, now: noon);
      await notifyNewVersion(app.store, now: noon.add(const Duration(hours: 5)));
      expect(asked, 2);
      expect(shown(), isEmpty);
      newer = () => 80;
      await notifyNewVersion(app.store, now: noon.add(const Duration(hours: 6)));
      expect(shown(), hasLength(1));
    });

    test('tapping it opens the Play update, also while the app is still checking', () async {
      final started = <String>[];
      play((m) {
        started.add(m);
        return m == 'checkForUpdate' ? _answer() : throw PlatformException(code: 'USER_DENIED_UPDATE');
      });
      updateRequest.addListener(update.open);
      addTearDown(() => updateRequest.removeListener(update.open));
      currentTab.value = 3;
      unawaited(update.check()); // what Home does when it opens
      openFromNotification('update|play');
      await pumpEventQueue();
      expect(currentTab.value, 0);
      expect(started, ['checkForUpdate', 'startFlexibleUpdate']);
    });
  });

  for (final lang in ['en', 'si', 'ta']) {
    testWidgets('the button walks through the update and fits: $lang', (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAllTestValues);
      final calls = <String>[];
      final download = Completer<Object?>();
      messenger.setMockMethodCallHandler(_events, (_) async => null);
      messenger.setMockMethodCallHandler(_play, (c) {
        calls.add(c.method);
        return switch (c.method) {
          'checkForUpdate' => Future.value(_answer()),
          'startFlexibleUpdate' => download.future,
          _ => Future.value(null),
        };
      });
      await app.store.setLanguage(lang);
      await t.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: SizedBox(width: 280, child: Align(child: UpdateButton(update)))))));
      expect(find.byType(Text), findsNothing);
      await update.check();
      await t.pump();
      expect(find.text(app.s.t('updNew')), findsOneWidget); // says what the button is for
      expect(t.getSize(find.byType(UpdateButton)).width, lessThanOrEqualTo(280));
      await t.tap(find.text(app.s.t('updBtn')));
      await t.pump();
      await status(2);
      await t.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      download.complete(null);
      await t.pump();
      await t.pump();
      await t.tap(find.text(app.s.t('updRestart')));
      expect(calls.last, 'completeFlexibleUpdate');
    });
  }
}
