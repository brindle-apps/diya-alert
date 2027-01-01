import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/station.dart';

/// One Android channel per stage so each gets its own sound and importance.
/// Users can still fine-tune them in Android's own notification settings.
class Notifier {
  static final plugin = FlutterLocalNotificationsPlugin();

  /// Android FLAG_INSISTENT: the sound repeats until the user opens or dismisses it.
  static final _insistent = Int32List.fromList(<int>[4]);

  static const _channels = {
    FloodStatus.alert: ('river_alert', 'Alert level', 'River reached Alert level: be ready', Importance.high),
    FloodStatus.minor: ('river_minor_v2', 'Minor flood warning', 'Prepare to leave: repeating alarm until you open it', Importance.max),
    FloodStatus.major: ('river_major_v2', 'Major flood alarm', 'Move to higher ground: loud, repeating alarm', Importance.max),
    FloodStatus.critical: ('river_critical_v2', 'Critical flood alarm', 'Loud alarm and full-screen action page', Importance.max),
  };
  static const _info = ('river_info', 'River updates', 'Early warnings and all-clear messages', Importance.defaultImportance);

  /// Android fixes a channel's sound when it is created, so a new sound needs a new channel.
  static const _oldChannels = ['river_major', 'river_critical'];

  /// Major and above ring with the phone's own alarm tone, not the short message sound.
  static const _alarmTone = UriAndroidNotificationSound('content://settings/system/alarm_alert');
  static final _alarmVibration = Int64List.fromList(<int>[0, 1000, 400, 1000, 400, 1000]);

  static AndroidNotificationSound? _sound(FloodStatus s) => s.rank >= FloodStatus.major.rank ? _alarmTone : null;
  static Int64List? _vibration(FloodStatus s) => s.rank >= FloodStatus.major.rank ? _alarmVibration : null;
  static AudioAttributesUsage _usage(bool loud) => loud ? AudioAttributesUsage.alarm : AudioAttributesUsage.notification;

  static Future<void> init({void Function(String? payload, String? actionId)? onTap}) async {
    Future<void> start(String icon) => plugin.initialize(
          InitializationSettings(
            android: AndroidInitializationSettings(icon),
            iOS: const DarwinInitializationSettings(
              requestAlertPermission: false,
              requestBadgePermission: false,
              requestSoundPermission: false,
            ),
          ),
          onDidReceiveNotificationResponse: (r) => onTap?.call(r.payload, r.actionId),
          onDidReceiveBackgroundNotificationResponse: notificationBackgroundTap,
        );
    try {
      // Android draws the status bar icon as a white shape; the launcher icon became a plain blob.
      await start('ic_stat_flood');
    } on PlatformException {
      await start('@mipmap/ic_launcher'); // alerts matter more than the right icon
    }
    final android = plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      for (final id in _oldChannels) {
        await android.deleteNotificationChannel(id);
      }
      await android.createNotificationChannel(const AndroidNotificationChannel(
        'river_followup',
        'Safety check',
        description: 'Asks if you are safe during a major flood',
        importance: Importance.max,
        audioAttributesUsage: AudioAttributesUsage.alarm,
      ));
      for (final e in _channels.entries) {
        final c = e.value;
        await android.createNotificationChannel(AndroidNotificationChannel(
          c.$1,
          c.$2,
          description: c.$3,
          importance: c.$4,
          playSound: true,
          enableVibration: true,
          sound: _sound(e.key),
          vibrationPattern: _vibration(e.key),
          audioAttributesUsage: _usage(e.key.rank >= FloodStatus.minor.rank),
        ));
      }
      await android.createNotificationChannel(AndroidNotificationChannel(
        _info.$1,
        _info.$2,
        description: _info.$3,
        importance: _info.$4,
      ));
    }
  }

  /// Asks for permission to show notifications (Android 13+, iOS) and full-screen alarms (Android 14+).
  static Future<void> requestPermissions() async {
    final android = plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await android?.requestNotificationsPermission();
    final ios = plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    await ios?.requestPermissions(alert: true, badge: true, sound: true);
  }

  /// True when Android lets this app show notifications (false after the user denied or switched them off).
  static Future<bool> enabled() async {
    final android = plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return true;
    return await android.areNotificationsEnabled() ?? true;
  }

  static int _id(Station s) => s.deviceKey.hashCode & 0x7fffffff;

  /// Stops the repeating alarm and removes the notification for this river.
  /// Called when someone opens the alert, or when the river drops back.
  static Future<void> acknowledge(String deviceKey) async {
    final id = deviceKey.hashCode & 0x7fffffff;
    await plugin.cancel(id);
    await plugin.cancel((id + 1) & 0x7fffffff); // the repeat, as scheduled by older versions
    await plugin.cancel((id + 2) & 0x7fffffff);
    await plugin.cancel((id + 3) & 0x7fffffff); // a test alert
  }

  /// How long a test alert from Settings rings. A real one rings until it is opened.
  static const testRing = Duration(seconds: 12);
  static Timer? _testEnd;

  static Future<void> flood({
    required Station station,
    required FloodStatus status,
    required String title,
    required String body,
    required String pictureLine,
    required String lang,
    bool test = false,
  }) async {
    final c = _channels[status];
    if (c == null) return;
    // Android only paints a notification's background for foreground services, and newer phones also
    // ignore the icon and title colours. So a coloured sign and picture carry the level, plus the dot.
    final dot = switch (status) {
      FloodStatus.alert => '🟡',
      FloodStatus.minor => '🟠',
      _ => '🔴',
    };
    final hex = '#${(status.strongFor(dark: false).toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    final stageKey = status == FloodStatus.alert ? 'alert' : status == FloodStatus.minor ? 'minor' : 'major';
    final plainTitle = '$dot $title';
    final htmlTitle = '<b><font color="$hex">$dot $title</font></b>';
    final loud = status.rank >= FloodStatus.minor.rank; // Minor and above keep ringing
    final sign = DrawableResourceAndroidBitmap('notif_icon_$stageKey');
    NotificationDetails details({required bool picture, bool silent = false}) => NotificationDetails(
      android: AndroidNotificationDetails(
        c.$1,
        c.$2,
        channelDescription: c.$3,
        importance: c.$4,
        priority: loud ? Priority.max : Priority.high,
        sound: _sound(status),
        vibrationPattern: _vibration(status),
        audioAttributesUsage: _usage(loud),
        category: loud ? AndroidNotificationCategory.alarm : AndroidNotificationCategory.status,
        // Readable on the lock screen even when the phone hides other apps' notifications there.
        visibility: NotificationVisibility.public,
        fullScreenIntent: false,
        // Cannot be swiped away or silenced by pulling the shade; opening the alert stops it.
        ongoing: loud && !test,
        autoCancel: !loud || test,
        silent: silent,
        // Android itself ends a ringing test, in case the app is closed before it can.
        timeoutAfter: test && loud && !silent ? testRing.inMilliseconds + 3000 : null,
        // No buttons: Minor and above cannot be swiped away, so the only way to stop them is to
        // tap the notification, which opens the alert page.
        additionalFlags: loud && !silent ? _insistent : null,
        color: status.strongFor(dark: false),
        largeIcon: picture ? sign : null,
        // Drawn by scripts/notif_pictures.js: the level and what to do, in the person's language.
        styleInformation: picture
            ? BigPictureStyleInformation(
                DrawableResourceAndroidBitmap('notif_picture_${stageKey}_$lang'),
                contentTitle: htmlTitle,
                htmlFormatContentTitle: true,
                summaryText: pictureLine,
                hideExpandedLargeIcon: true,
              )
            : BigTextStyleInformation(body, contentTitle: htmlTitle, htmlFormatContentTitle: true),
        ticker: plainTitle,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentSound: !silent,
        interruptionLevel: loud ? InterruptionLevel.timeSensitive : InterruptionLevel.active,
      ),
    );
    final payload = '${status.name}|${station.deviceKey}';
    // A test has its own id, so it never replaces or stops a real alert for the same river.
    final id = test ? (_id(station) + 3) & 0x7fffffff : _id(station);
    Future<void> send(NotificationDetails d) async {
      await plugin.show(id, plainTitle, body, d, payload: payload);
      if (loud && !test) {
        // Pulling down the shade silences a single ring, so ring again every minute
        // until someone opens the alert (or the river drops). Same id, so it stays one notification.
        await plugin.periodicallyShow(id, plainTitle, body, RepeatInterval.everyMinute, d,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle, payload: payload);
      }
    }

    if (test) _testEnd?.cancel();
    var picture = true;
    try {
      await send(details(picture: true));
    } on PlatformException {
      picture = false; // the warning matters more than its picture
      await send(details(picture: false));
    }
    if (test && loud) {
      // Stop the sound but leave the test there to look at, unless it was opened or swiped away.
      _testEnd = Timer(testRing, () async {
        final active = await plugin.getActiveNotifications();
        if (!active.any((n) => n.id == id)) return;
        await plugin.cancel(id);
        await send(details(picture: picture, silent: true));
      });
    }
  }

  /// "Are you safe?" check, sent while a river stays at Major or above.
  static Future<void> followUp({required Station station, required String title, required String body, required String safe, required String help}) async {
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        'river_followup',
        'Safety check',
        channelDescription: 'Asks if you are safe during a major flood',
        importance: Importance.max,
        priority: Priority.max,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        visibility: NotificationVisibility.public,
        category: AndroidNotificationCategory.alarm,
        ongoing: true,
        autoCancel: false,
        styleInformation: BigTextStyleInformation(body),
        actions: [
          AndroidNotificationAction('safe', safe, showsUserInterface: true, cancelNotification: true),
          AndroidNotificationAction('help', help, showsUserInterface: true, cancelNotification: true),
        ],
      ),
      iOS: const DarwinNotificationDetails(interruptionLevel: InterruptionLevel.timeSensitive),
    );
    await plugin.show((_id(station) + 2) & 0x7fffffff, title, body, details, payload: 'followup|${station.deviceKey}');
  }

  /// A new official DMC warning that names a river the person watches. [rank] 1 = single
  /// notification, 2+ = repeats every minute and cannot be swiped away until the warning is opened.
  static Future<void> warning({required String id, required String title, required String body, int rank = 1}) async {
    final loud = rank >= 2;
    final details = NotificationDetails(
      android: AndroidNotificationDetails(loud ? 'official_warning_loud' : 'official_warning',
          loud ? 'Official DMC warnings (orange / red)' : 'Official DMC warnings',
          channelDescription: 'Flood warnings published by the DMC for your rivers',
          importance: loud ? Importance.max : Importance.high,
          priority: loud ? Priority.max : Priority.high,
          // This also sets the channel's sound: orange and red ring on silent, like a flood alarm.
          audioAttributesUsage: _usage(loud),
          visibility: NotificationVisibility.public,
          category: AndroidNotificationCategory.alarm,
          ongoing: loud,
          autoCancel: !loud,
          additionalFlags: loud ? _insistent : null,
          styleInformation: BigTextStyleInformation(body)),
      iOS: const DarwinNotificationDetails(interruptionLevel: InterruptionLevel.timeSensitive),
    );
    final nid = id.hashCode & 0x7fffffff;
    await plugin.show(nid, title, body, details, payload: 'warning|warnings');
    if (loud) {
      await plugin.periodicallyShow(nid, title, body, RepeatInterval.everyMinute, details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle, payload: 'warning|warnings');
    }
  }

  /// The DMC withdrew a warning: a normal note, or a soundless one at night.
  static Future<void> warningEnded(
      {required String id, required String title, required String body, bool silent = false}) async {
    await plugin.show(id.hashCode & 0x7fffffff, title, body, _infoDetails(body, silent), payload: 'warning|warnings');
  }

  /// Opening the warnings page stops any repeating warning alarm.
  static Future<void> acknowledgeWarnings(Iterable<String> ids) async {
    for (final id in ids) {
      final nid = id.hashCode & 0x7fffffff;
      await plugin.cancel(nid);
      await plugin.cancel((nid + 1) & 0x7fffffff);
    }
  }

  static NotificationDetails _infoDetails(String body, bool silent) => NotificationDetails(
        android: AndroidNotificationDetails(_info.$1, _info.$2,
            channelDescription: _info.$3,
            importance: _info.$4,
            silent: silent,
            visibility: NotificationVisibility.public,
            styleInformation: BigTextStyleInformation(body)),
        iOS: DarwinNotificationDetails(presentSound: !silent),
      );

  static const _updateId = 1; // rivers and warnings use hashes of their names

  /// A newer version is on Google Play: one ordinary notification that can be swiped away. It has its
  /// own channel, so switching it off in the phone settings leaves every flood alert on.
  static Future<void> update({required String title, required String body}) => plugin.show(
        _updateId,
        title,
        body,
        NotificationDetails(
          android: AndroidNotificationDetails('app_update', 'App updates',
              channelDescription: 'Tells you when a new version of the app is ready',
              category: AndroidNotificationCategory.recommendation,
              styleInformation: BigTextStyleInformation(body)),
        ),
        payload: 'update|play',
      );

  static Future<void> clearUpdate() => plugin.cancel(_updateId);

  static Future<void> info(
      {required Station station, required String title, required String body, bool silent = false}) async {
    await acknowledge(station.deviceKey);
    await plugin.show(_id(station), title, body, _infoDetails(body, silent), payload: 'info|${station.deviceKey}');
  }
}

/// Runs without opening the app when someone presses OK on an alarm notification:
/// stops the repeating alarm and records that this stage was seen.
@pragma('vm:entry-point')
void notificationBackgroundTap(NotificationResponse r) async {
  final parts = (r.payload ?? '').split('|');
  if (parts.length != 2 || r.actionId != 'seen') return;
  await Notifier.acknowledge(parts[1]);
  final p = await SharedPreferences.getInstance();
  await p.setString('ack_${parts[1]}', parts[0]);
  await p.setString('ack_time_${parts[1]}', DateTime.now().toIso8601String());
}
