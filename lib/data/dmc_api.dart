import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../models/station.dart';

/// River levels come from the Disaster Management Centre (DMC) bulletins.
///
/// A scheduled GitHub Action (see .github/workflows/dmc-data.yml and scripts/dmc_fetch.py)
/// reads each new DMC bulletin PDF and publishes `data/latest.json`. The app only reads that
/// small JSON file, so phones never download or parse PDFs.
///
/// IMPORTANT: this URL only works while the repository is public (or if you host the JSON
/// elsewhere, e.g. GitHub Pages). Change [dataUrl] to wherever you publish it.
class DmcApi {
  static const dataUrl = 'https://raw.githubusercontent.com/dilshana-dasthakeer/diya-alert/main/data/latest.json';
  static const timeout = Duration(seconds: 20);

  final http.Client _client;
  DmcApi([http.Client? client]) : _client = client ?? http.Client();

  Future<String> fetchBody() async {
    final res = await _client.get(Uri.parse(dataUrl)).timeout(timeout);
    if (res.statusCode != 200) {
      throw Exception('River data unavailable (${res.statusCode})');
    }
    return utf8.decode(res.bodyBytes);
  }

  static Snapshot parse(String body) {
    final json = jsonDecode(body) as Map<String, dynamic>;
    final issued = DateTime.tryParse('${json['issued']}') ?? DateTime.now();
    final stations = <Station>[];
    final readings = <String, List<Reading>>{};
    for (final raw in (json['stations'] as List? ?? const [])) {
      if (raw is! Map) continue;
      final j = Map<String, dynamic>.from(raw);
      final s = Station.fromDmc(j);
      stations.add(s);
      final pts = <Reading>[];
      for (final r in (j['readings'] as List? ?? const [])) {
        if (r is! Map) continue;
        final t = DateTime.tryParse('${r['time']}');
        final v = r['level'];
        if (t != null && v is num) pts.add(Reading(t.toLocal(), v.toDouble()));
      }
      pts.sort((a, b) => a.time.compareTo(b.time));
      readings[s.deviceKey] = pts;
    }
    stations.sort((a, b) => a.location.compareTo(b.location));
    return Snapshot(issued.toLocal(), stations, readings);
  }
}

/// One published bulletin: every station plus its latest readings.
class Snapshot {
  final DateTime issued;
  final List<Station> stations;
  final Map<String, List<Reading>> readings;
  const Snapshot(this.issued, this.stations, this.readings);
}

/// Made-up readings for trying the app and testing alerts. The UI labels it "Demo data".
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
