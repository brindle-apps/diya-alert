import 'package:flutter/material.dart';

import '../app_state.dart';

/// Danger stages, in increasing order. The order matters: escalation compares indexes.
enum FloodStatus { normal, alert, minor, major, critical }

extension FloodStatusX on FloodStatus {
  int get rank => index;

  static FloodStatus fromName(String name) {
    switch (name.toLowerCase()) {
      case 'alert':
        return FloodStatus.alert;
      case 'minor':
        return FloodStatus.minor;
      case 'major':
        return FloodStatus.major;
      case 'critical':
        return FloodStatus.critical;
      default:
        return FloodStatus.normal;
    }
  }

  /// Text and icons on top of [chip]. Major flood is solid red with white in dark mode:
  /// red on dark red is hard to see.
  Color get onChip => this == FloodStatus.major && Palette.dark ? Colors.white : ink;

  /// Stage-coloured text on a page or card. On a [chip] background use [onChip].
  Color get ink {
    switch (this) {
      case FloodStatus.normal:
        return Palette.dark ? const Color(0xFF7BE0AE) : const Color(0xFF1E6B45);
      case FloodStatus.alert:
        return Palette.dark ? const Color(0xFFFFD773) : const Color(0xFF6B4A00);
      case FloodStatus.minor:
        return Palette.dark ? const Color(0xFFFFB68A) : const Color(0xFF8A3A00);
      case FloodStatus.major:
        return Palette.dark ? const Color(0xFFFFAAAA) : const Color(0xFFA31818);
      case FloodStatus.critical:
        return Colors.white;
    }
  }

  Color get chip {
    switch (this) {
      case FloodStatus.normal:
        return Palette.dark ? const Color(0xFF0F3B2C) : const Color(0xFFDDF3E6);
      case FloodStatus.alert:
        return Palette.dark ? const Color(0xFF43320C) : const Color(0xFFFFF1C7);
      case FloodStatus.minor:
        return Palette.dark ? const Color(0xFF4A2812) : const Color(0xFFFFE3CF);
      case FloodStatus.major:
        return Palette.dark ? const Color(0xFFC62828) : const Color(0xFFFDE2E2);
      case FloodStatus.critical:
        return const Color(0xFF8E0E0E);
    }
  }

  /// Strong colour for bars, lines and borders; brighter in dark mode. Not for text or behind text.
  Color get strong => strongFor(dark: Palette.dark);

  /// Notifications use the light one always: they sit on the phone's own background.
  Color strongFor({required bool dark}) {
    switch (this) {
      case FloodStatus.normal:
        return dark ? const Color(0xFF35B880) : const Color(0xFF2E9E62);
      case FloodStatus.alert:
        return dark ? const Color(0xFFF5BC2F) : const Color(0xFFD9A400);
      case FloodStatus.minor:
        return dark ? const Color(0xFFFF8A3D) : const Color(0xFFE06A10);
      case FloodStatus.major:
        return dark ? const Color(0xFFF2555A) : const Color(0xFFC21F1F);
      case FloodStatus.critical:
        return const Color(0xFF8E0E0E);
    }
  }
}

class AlertLevel {
  final FloodStatus status;
  final double value;
  const AlertLevel(this.status, this.value);
}

class Reading {
  final DateTime time;
  final double level;
  const Reading(this.time, this.level);
}

/// One river gauge, as listed in the DMC bulletin.
class Station {
  final String deviceKey; // stable id, e.g. "mahaweli_ganga_peradeniya"
  final String location; // "Mahaweli Ganga (Peradeniya)"
  final String region; // the river, used to group stations in the setup list
  final double maxLevel; // top of the level bar, metres
  final List<AlertLevel> levels; // sorted low to high; DMC publishes Alert, Minor, Major

  const Station({
    required this.deviceKey,
    required this.location,
    required this.region,
    required this.maxLevel,
    required this.levels,
  });

  /// "Kalu Ganga (Ratnapura)" -> river "Kalu Ganga", place "Ratnapura".
  String get river {
    final i = location.indexOf('(');
    return i > 0 ? location.substring(0, i).trim() : location;
  }

  String get place {
    final m = RegExp(r'\(([^)]*)\)').firstMatch(location);
    return m != null ? m.group(1)!.trim() : prettyName(region);
  }

  FloodStatus statusFor(double level) {
    var s = FloodStatus.normal;
    for (final l in levels) {
      if (level >= l.value) s = l.status;
    }
    return s;
  }

  AlertLevel? levelFor(FloodStatus s) {
    for (final l in levels) {
      if (l.status == s) return l;
    }
    return null;
  }

  /// The next threshold above [level], if any.
  AlertLevel? nextAbove(double level) {
    for (final l in levels) {
      if (l.value > level) return l;
    }
    return null;
  }

  /// One entry of `stations` in data/latest.json (levels already in metres).
  factory Station.fromDmc(Map<String, dynamic> j) {
    double d(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
    final alert = d(j['alert']), minor = d(j['minor']), major = d(j['major']);
    final river = '${j['river']}'.trim();
    final station = '${j['station']}'.trim();
    return Station(
      deviceKey: '${j['key']}',
      location: '$river ($station)',
      region: river.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_'),
      maxLevel: (major * 1.25).ceilToDouble().clamp(2.0, 100.0).toDouble(),
      levels: [
        AlertLevel(FloodStatus.alert, alert),
        AlertLevel(FloodStatus.minor, minor),
        AlertLevel(FloodStatus.major, major),
      ],
    );
  }
}

/// e.g. "Mon 7 Dec, 6:30 PM", in Sri Lanka time.
String formatReadingTime(DateTime t) {
  final l = t.toUtc().add(const Duration(hours: 5, minutes: 30));
  const d = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final h12 = l.hour % 12 == 0 ? 12 : l.hour % 12;
  return '${d[l.weekday - 1]} ${l.day} ${m[l.month - 1]}, $h12:${l.minute.toString().padLeft(2, '0')} ${l.hour < 12 ? 'AM' : 'PM'}';
}

String prettyName(String key) => key
    .replaceAll('_region', '')
    .split('_')
    .where((w) => w.isNotEmpty)
    .map((w) => w[0].toUpperCase() + w.substring(1))
    .join(' ');

/// A station plus its latest readings.
class StationState {
  final Station station;
  final List<Reading> readings; // oldest first
  final String? error;

  const StationState(this.station, this.readings, {this.error});

  Reading? get latest => readings.isEmpty ? null : readings.last;
  double? get level => latest?.level;
  FloodStatus get status =>
      level == null ? FloodStatus.normal : station.statusFor(level!);

  /// Metres per hour over roughly the last hour; positive = rising.
  double? get ratePerHour {
    if (readings.length < 2) return null;
    final last = readings.last;
    Reading ref = readings.first;
    for (final r in readings.reversed) {
      if (last.time.difference(r.time).inMinutes >= 60) {
        ref = r;
        break;
      }
    }
    final mins = last.time.difference(ref.time).inMinutes;
    if (mins <= 0) return null;
    return (last.level - ref.level) * 60 / mins;
  }

  /// Hours until the next threshold at the current rate, if rising.
  double? hoursToNext() {
    final rate = ratePerHour;
    final lv = level;
    if (rate == null || lv == null || rate <= 0.01) return null;
    final next = station.nextAbove(lv);
    if (next == null) return null;
    return (next.value - lv) / rate;
  }
}
