import 'package:diya_alert/data/dmc_api.dart';
import 'package:diya_alert/models/station.dart';
import 'package:flutter_test/flutter_test.dart';

// Same shape that scripts/dmc_fetch.py writes to data/latest.json.
const sample = '''
{"source":"Disaster Management Centre, Sri Lanka (dmc.gov.lk)","issued":"2026-12-03T09:30:00+05:30","stations":[
 {"key":"mahaweli_ganga_peradeniya","river":"Mahaweli Ganga","station":"Peradeniya","unit":"m",
  "alert":5.0,"minor":7.0,"major":9.0,
  "readings":[{"time":"2026-12-03T08:00:00+05:30","level":2.62},{"time":"2026-12-03T09:00:00+05:30","level":2.6}],
  "remarks":"Normal","trend":null,"rain24h":13.5},
 {"key":"kalu_ganga_putupaula","river":"Kalu Ganga","station":"Putupaula","unit":"m",
  "alert":3.0,"minor":4.0,"major":5.0,
  "readings":[{"time":"2026-12-03T08:00:00+05:30","level":3.2},{"time":"2026-12-03T09:00:00+05:30","level":3.8}],
  "remarks":"Alert","trend":"Rising","rain24h":21.8}
]}
''';

void main() {
  test('parses stations, thresholds and readings', () {
    final snap = DmcApi.parse(sample);
    expect(snap.stations.length, 2);
    final s = snap.stations.firstWhere((x) => x.deviceKey == 'mahaweli_ganga_peradeniya');
    expect(s.river, 'Mahaweli Ganga');
    expect(s.place, 'Peradeniya');
    expect(s.levels.map((l) => l.value), [5.0, 7.0, 9.0]);
    expect(snap.readings[s.deviceKey]!.length, 2);
  });

  test('status ladder', () {
    final s = DmcApi.parse(sample)
        .stations
        .firstWhere((x) => x.deviceKey == 'mahaweli_ganga_peradeniya');
    expect(s.statusFor(2.0), FloodStatus.normal);
    expect(s.statusFor(5.0), FloodStatus.alert);
    expect(s.statusFor(7.5), FloodStatus.minor);
    expect(s.statusFor(9.1), FloodStatus.major);
  });

  test('rise rate and time to next level', () {
    final snap = DmcApi.parse(sample);
    final s = snap.stations.firstWhere((x) => x.deviceKey == 'kalu_ganga_putupaula');
    final st = StationState(s, snap.readings[s.deviceKey]!);
    expect(st.status, FloodStatus.alert); // 3.8 m: above Alert (3.0), below Minor (4.0)
    expect(st.ratePerHour, closeTo(0.6, 0.01));
    expect(st.hoursToNext(), closeTo(0.33, 0.05));
  });
}
