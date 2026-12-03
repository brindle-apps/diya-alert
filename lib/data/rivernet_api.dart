import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../models/station.dart';

/// Talks to RiverNet's public cache API (the same one rivernet.lk uses).
///
/// VERIFIED: `api/overview/region-devices` returns every gauge with its alert thresholds.
/// NOT VERIFIED: the readings endpoint. rivernet.lk's app calls
/// `api/reports/river-level/chart/<deviceKey>`, but it refused requests without the
/// parameters the site adds. Confirm the exact URL and response with RiverNet
/// (Leecom Scada Systems) and adjust [readingsUrl] / [parseReadings] if needed.
class RiverNetApi {
  static const base = 'https://api.rivernet.lk/cache-api.php';
  static const timeout = Duration(seconds: 20);

  final http.Client _client;
  RiverNetApi([http.Client? client]) : _client = client ?? http.Client();

  Uri _uri(String path) => Uri.parse('$base?path=${Uri.encodeComponent(path)}');

  /// All river-level gauges, grouped by basin key.
  Future<String> fetchStationsBody() async {
    final res = await _client.get(_uri('api/overview/region-devices')).timeout(timeout);
    if (res.statusCode != 200) {
      throw Exception('Station list failed (${res.statusCode})');
    }
    return res.body;
  }

  static List<Station> parseStations(String body) {
    final json = jsonDecode(body) as Map<String, dynamic>;
    final results = (json['results'] as Map?) ?? const {};
    final basins = (results['basinRiverDevices'] as Map?) ?? const {};
    final seen = <String>{};
    final out = <Station>[];
    basins.forEach((basin, list) {
      if (list is! List) return;
      for (final d in list.whereType<Map>()) {
        final type = '${d['type']}';
        if (type != 'river_level' && type != 'river_rain') continue;
        final s = Station.fromJson(Map<String, dynamic>.from(d), '$basin');
        if (s.levels.isEmpty || !seen.add(s.deviceKey)) continue;
        out.add(s);
      }
    });
    out.sort((a, b) => a.location.compareTo(b.location));
    return out;
  }

  /// Change this once the real readings URL is confirmed.
  Uri readingsUrl(Station s) => _uri('api/reports/river-level/chart/${s.deviceKey}');

  Future<List<Reading>> fetchReadings(Station s) async {
    final res = await _client.get(readingsUrl(s)).timeout(timeout);
    if (res.statusCode != 200) {
      throw Exception('Readings unavailable (${res.statusCode})');
    }
    final readings = parseReadings(res.body).map((r) => Reading(r.time, s.normalise(r.level))).toList();
    if (readings.isEmpty) throw Exception('No readings in response');
    return readings;
  }

  /// Tolerant parser: finds the longest list of time/value points anywhere in the JSON.
  /// Handles Highcharts-style `[[epochMs, value], ...]` and `[{time/date/x, value/level/y}, ...]`.
  static List<Reading> parseReadings(String body) {
    final found = <List<Reading>>[];
    void walk(dynamic node) {
      if (node is List) {
        final pts = <Reading>[];
        for (final e in node) {
          final r = _point(e);
          if (r != null) pts.add(r);
        }
        if (pts.length >= 2 && pts.length >= node.length * 0.8) found.add(pts);
        for (final e in node) {
          if (e is Map || e is List) walk(e);
        }
      } else if (node is Map) {
        node.values.forEach(walk);
      }
    }

    walk(jsonDecode(body));
    if (found.isEmpty) return const [];
    found.sort((a, b) => b.length.compareTo(a.length));
    final best = found.first..sort((a, b) => a.time.compareTo(b.time));
    return best;
  }

  static Reading? _point(dynamic e) {
    dynamic t;
    dynamic v;
    if (e is List && e.length >= 2) {
      t = e[0];
      v = e[1];
    } else if (e is Map) {
      for (final k in const ['time', 'timestamp', 'date', 'datetime', 'x', 't', 'recordedAt']) {
        if (e.containsKey(k)) {
          t = e[k];
          break;
        }
      }
      for (final k in const ['value', 'level', 'waterLevel', 'reading', 'y', 'v']) {
        if (e.containsKey(k)) {
          v = e[k];
          break;
        }
      }
    }
    final time = _time(t);
    final val = v is num ? v.toDouble() : double.tryParse('$v');
    if (time == null || val == null) return null;
    return Reading(time, val);
  }

  static DateTime? _time(dynamic t) {
    if (t is num) {
      final n = t.toInt();
      // seconds vs milliseconds
      return DateTime.fromMillisecondsSinceEpoch(n < 100000000000 ? n * 1000 : n);
    }
    if (t is String) return DateTime.tryParse(t.replaceFirst(' ', 'T'));
    return null;
  }
}

/// Made-up readings for trying the app and testing alerts. Never shown as live data:
/// the UI labels it "Demo".
class DemoData {
  static List<Reading> readingsFor(Station s, {FloodStatus? forceStatus}) {
    final now = DateTime.now();
    final rnd = Random(s.deviceKey.hashCode);
    final alert = s.levelFor(FloodStatus.alert)?.value ?? s.maxLevel * 0.5;
    double target;
    if (forceStatus != null && forceStatus != FloodStatus.normal) {
      final l = s.levelFor(forceStatus)?.value ?? alert;
      target = l + 0.2;
    } else {
      target = alert * (0.3 + rnd.nextDouble() * 0.4);
    }
    final start = target - (forceStatus != null ? 2.0 : 0.3);
    return List.generate(96, (i) {
      final f = i / 95;
      final wobble = sin(i / 6) * 0.05;
      return Reading(now.subtract(Duration(minutes: (95 - i) * 15)), start + (target - start) * f + wobble);
    });
  }
}
