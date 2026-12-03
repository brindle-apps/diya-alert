import 'package:flutter/material.dart';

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

  /// Text colour on the pale chip background (passes 4.5:1).
  Color get ink {
    switch (this) {
      case FloodStatus.normal:
        return const Color(0xFF1E6B45);
      case FloodStatus.alert:
        return const Color(0xFF6B4A00);
      case FloodStatus.minor:
        return const Color(0xFF8A3A00);
      case FloodStatus.major:
        return const Color(0xFFA31818);
      case FloodStatus.critical:
        return Colors.white;
    }
  }

  Color get chip {
    switch (this) {
      case FloodStatus.normal:
        return const Color(0xFFDDF3E6);
      case FloodStatus.alert:
        return const Color(0xFFFFF1C7);
      case FloodStatus.minor:
        return const Color(0xFFFFE3CF);
      case FloodStatus.major:
        return const Color(0xFFFDE2E2);
      case FloodStatus.critical:
        return const Color(0xFF8E0E0E);
    }
  }

  /// Strong colour for bars, lines and borders.
  Color get strong {
    switch (this) {
      case FloodStatus.normal:
        return const Color(0xFF2E9E62);
      case FloodStatus.alert:
        return const Color(0xFFD9A400);
      case FloodStatus.minor:
        return const Color(0xFFE06A10);
      case FloodStatus.major:
        return const Color(0xFFC21F1F);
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

/// One river gauge, as listed by RiverNet's region-devices feed.
class Station {
  final String unitId;
  final String deviceKey;
  final String location; // e.g. "Kalu Ganga (Ratnapura)"
  final String region; // e.g. "ratnapura"
  final String basin; // e.g. "mahaweli_river"
  final double maxLevel;
  final double offset;
  final double? subtractFrom;
  final List<AlertLevel> levels; // sorted low to high

  const Station({
    required this.unitId,
    required this.deviceKey,
    required this.location,
    required this.region,
    required this.basin,
    required this.maxLevel,
    required this.offset,
    required this.subtractFrom,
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

  /// Converts a raw gauge value to a river level, as RiverNet's settings describe.
  /// ASSUMPTION: confirm the meaning of offset / constantValueToSubtractReadingFrom with RiverNet.
  double normalise(double raw) {
    final v = subtractFrom != null ? subtractFrom! - raw : raw;
    return v + offset;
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

  factory Station.fromJson(Map<String, dynamic> j, String basin) {
    double toD(dynamic v, [double d = 0]) =>
        v == null ? d : (v is num ? v.toDouble() : double.tryParse('$v') ?? d);
    final raw = (j['alertLevels'] as List?) ?? const [];
    final levels = raw
        .whereType<Map>()
        .map((e) => AlertLevel(
              FloodStatusX.fromName('${e['name']}'),
              toD(e['value']),
            ))
        .where((l) => l.status != FloodStatus.normal)
        .toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    return Station(
      unitId: '${j['unitId']}',
      deviceKey: '${j['deviceKey']}',
      location: '${j['location'] ?? j['unitId']}',
      region: '${j['region'] ?? basin}',
      basin: basin,
      maxLevel: toD(j['maxLevel'], 12),
      offset: toD(j['offset']),
      subtractFrom: j['constantValueToSubtractReadingFrom'] == null
          ? null
          : toD(j['constantValueToSubtractReadingFrom']),
      levels: levels,
    );
  }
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
