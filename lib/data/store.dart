import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/station.dart';

/// Everything the app remembers on the phone. Also used by the background check,
/// so it must not depend on Flutter widgets.
class Store {
  static const _kLang = 'lang';
  static const _kWatched = 'watched';
  static const _kBody = 'bulletin_json';
  static const _kNotified = 'notified_';
  static const _kAlertOn = 'notify_alert';
  static const _kMinorOn = 'notify_minor';
  static const _kEarly = 'early_warning';
  static const _kDemo = 'demo_mode';
  static const _kFamily = 'family_numbers';

  final SharedPreferences p;
  Store(this.p);

  static Future<Store> open() async => Store(await SharedPreferences.getInstance());

  String? get language => p.getString(_kLang);
  Future<void> setLanguage(String code) => p.setString(_kLang, code);

  /// 'system' (follow the phone, the default), 'light' or 'dark'.
  String get themeMode => p.getString('theme_mode') ?? 'system';
  Future<void> setThemeMode(String mode) => p.setString('theme_mode', mode);

  bool get walkthroughSeen => p.getBool('walkthrough_seen') ?? false;
  Future<void> setWalkthroughSeen() => p.setBool('walkthrough_seen', true);

  /// "Not now" on the update card: remembers which version was put off, and when.
  Future<void> snoozeUpdate(int version) async {
    await p.setInt('update_later_version', version);
    await p.setInt('update_later_at', DateTime.now().millisecondsSinceEpoch);
  }

  bool updateSnoozed(int version, Duration length) {
    final at = p.getInt('update_later_at');
    if (at == null || p.getInt('update_later_version') != version) return false;
    return DateTime.now().millisecondsSinceEpoch - at < length.inMilliseconds;
  }

  List<String> get watched => p.getStringList(_kWatched) ?? const [];
  Future<void> setWatched(List<String> keys) => p.setStringList(_kWatched, keys);

  bool get notifyAlert => p.getBool(_kAlertOn) ?? true;
  Future<void> setNotifyAlert(bool v) => p.setBool(_kAlertOn, v);
  bool get notifyMinor => p.getBool(_kMinorOn) ?? true;
  Future<void> setNotifyMinor(bool v) => p.setBool(_kMinorOn, v);
  bool get earlyWarning => p.getBool(_kEarly) ?? true;
  Future<void> setEarlyWarning(bool v) => p.setBool(_kEarly, v);
  bool get demoMode => kShowDemo && (p.getBool(_kDemo) ?? false);
  Future<void> setDemoMode(bool v) => p.setBool(_kDemo, v);
  /// Which flood level demo mode pretends the rivers are at: normal, alert, minor or major.
  String get demoStage => p.getString('demo_stage') ?? 'normal';
  Future<void> setDemoStage(String v) => p.setString('demo_stage', v);

  bool get quietOn => p.getBool('quiet_on') ?? false;
  Future<void> setQuietOn(bool v) => p.setBool('quiet_on', v);
  int get quietFrom => p.getInt('quiet_from') ?? 22;
  int get quietTo => p.getInt('quiet_to') ?? 6;
  Future<void> setQuiet(int from, int to) async {
    await p.setInt('quiet_from', from);
    await p.setInt('quiet_to', to);
  }

  /// True when Alert/Minor sounds should wait (quiet hours are on and it is night).
  bool inQuietHours([DateTime? now]) {
    if (!quietOn) return false;
    final h = (now ?? DateTime.now()).hour;
    return quietFrom > quietTo ? (h >= quietFrom || h < quietTo) : (h >= quietFrom && h < quietTo);
  }

  List<String> get familyNumbers => p.getStringList(_kFamily) ?? const [];
  Future<void> setFamilyNumbers(List<String> v) => p.setStringList(_kFamily, v);

  /// The first family number is the one "Call family" rings.
  Future<void> setFirstFamilyNumber(String n) => setFamilyNumbers([n, ...familyNumbers.where((e) => e != n)]);

  /// The highest status we have already notified for a station, so each stage
  /// is announced once and only escalations make noise.
  FloodStatus lastNotified(String key) =>
      FloodStatus.values[(p.getInt('$_kNotified$key') ?? 0).clamp(0, FloodStatus.values.length - 1)];
  Future<void> setLastNotified(String key, FloodStatus s) => p.setInt('$_kNotified$key', s.index);

  /// Last bulletin saved on the phone, so the app and background check still work offline.
  Future<void> cacheBody(String body) => p.setString(_kBody, body);
  String? cachedBody() => p.getString(_kBody);

  static String encode(Object o) => jsonEncode(o);
}

/// Demo controls exist only in test APKs (built with --dart-define=SHOW_DEMO=true).
const bool kShowDemo = bool.fromEnvironment('SHOW_DEMO');
