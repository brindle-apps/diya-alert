import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/station.dart';
import 'rivernet_api.dart';

/// Everything the app remembers on the phone. Also used by the background check,
/// so it must not depend on Flutter widgets.
class Store {
  static const _kLang = 'lang';
  static const _kWatched = 'watched';
  static const _kStations = 'stations_json';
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

  List<String> get watched => p.getStringList(_kWatched) ?? const [];
  Future<void> setWatched(List<String> keys) => p.setStringList(_kWatched, keys);

  bool get notifyAlert => p.getBool(_kAlertOn) ?? true;
  Future<void> setNotifyAlert(bool v) => p.setBool(_kAlertOn, v);
  bool get notifyMinor => p.getBool(_kMinorOn) ?? true;
  Future<void> setNotifyMinor(bool v) => p.setBool(_kMinorOn, v);
  bool get earlyWarning => p.getBool(_kEarly) ?? true;
  Future<void> setEarlyWarning(bool v) => p.setBool(_kEarly, v);
  bool get demoMode => p.getBool(_kDemo) ?? false;
  Future<void> setDemoMode(bool v) => p.setBool(_kDemo, v);

  List<String> get familyNumbers => p.getStringList(_kFamily) ?? const [];
  Future<void> setFamilyNumbers(List<String> v) => p.setStringList(_kFamily, v);

  /// The highest status we have already notified for a station, so each stage
  /// is announced once and only escalations make noise.
  FloodStatus lastNotified(String key) =>
      FloodStatus.values[(p.getInt('$_kNotified$key') ?? 0).clamp(0, FloodStatus.values.length - 1)];
  Future<void> setLastNotified(String key, FloodStatus s) => p.setInt('$_kNotified$key', s.index);

  /// Station list cached so the app and background check work when the list call fails.
  Future<void> cacheStationsJson(String body) => p.setString(_kStations, body);
  List<Station> cachedStations() {
    final s = p.getString(_kStations);
    if (s == null) return const [];
    try {
      return RiverNetApi.parseStations(s);
    } catch (_) {
      return const [];
    }
  }

  static String encode(Object o) => jsonEncode(o);
}
