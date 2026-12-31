import 'dart:async';

import 'package:diya_alert/app_state.dart';
import 'package:diya_alert/data/store.dart';
import 'package:diya_alert/services/app_update.dart';
import 'package:diya_alert/widgets/update_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
    update = AppUpdate(app.store);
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

  test('"Not now" hides that version only', () async {
    play((_) => _answer());
    await update.check();
    expect(update.stage.value, UpdateStage.available);
    await update.later();
    await update.check();
    expect(update.stage.value, UpdateStage.none);
    play((_) => _answer(version: 51));
    await update.check();
    expect(update.stage.value, UpdateStage.available);
    await update.later();
    await app.store.p.setInt(
        'update_later_at', DateTime.now().subtract(AppUpdate.snooze).millisecondsSinceEpoch);
    await update.check();
    expect(update.stage.value, UpdateStage.available);
  });

  test('a download finished earlier is offered again after reopening', () async {
    play((_) => _answer(availability: 3, status: 11));
    await update.check();
    expect(update.stage.value, UpdateStage.ready);
  });

  test('declining on the Play dialog counts as "Not now"', () async {
    play((m) => m == 'checkForUpdate' ? _answer() : throw PlatformException(code: 'USER_DENIED_UPDATE'));
    await update.check();
    expect(await update.start(), isTrue);
    await update.check();
    expect(update.stage.value, UpdateStage.none);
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

  for (final lang in ['en', 'si', 'ta']) {
    testWidgets('the card walks through the update and fits: $lang', (t) async {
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
      await t.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: UpdateCard(update)))));
      expect(find.byType(Text), findsNothing);
      await update.check();
      await t.pump();
      expect(find.text(app.s.t('updTitle')), findsOneWidget);
      await t.tap(find.text(app.s.t('updBtn')));
      await t.pump();
      await status(2);
      await t.pump();
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      download.complete(null);
      await t.pump();
      await t.pump();
      await t.tap(find.text(app.s.t('updRestart')));
      expect(calls.last, 'completeFlexibleUpdate');
    });
  }
}
