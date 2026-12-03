import 'package:diya_alert/data/rivernet_api.dart';
import 'package:diya_alert/models/station.dart';
import 'package:flutter_test/flutter_test.dart';

// Shape taken from RiverNet's real region-devices response.
const sample = '''
{"results":{"basinRiverDevices":{"ratnapura":[{"unitId":"I97","deviceKey":"2bq292rf6uz","type":"river_level",
"location":"Kalu Ganga (Ratnapura)","maxLevel":12,"region":"ratnapura","offset":0,"showAlertLevels":true,
"alertLevels":[{"name":"alert","value":5.2,"color":"#A9FF6E"},{"name":"minor","value":7.5,"color":"#F9E973"},
{"name":"major","value":9.5,"color":"#FF9B2B"},{"name":"critical","value":10.5,"color":"#EC3E40"}],
"color":"#1f77b4","constantValueToSubtractReadingFrom":null}]},"basinRainDevices":{}},"debug":[]}
''';

void main() {
  test('parses stations and thresholds', () {
    final list = RiverNetApi.parseStations(sample);
    expect(list.length, 1);
    final s = list.first;
    expect(s.river, 'Kalu Ganga');
    expect(s.place, 'Ratnapura');
    expect(s.levels.map((l) => l.value), [5.2, 7.5, 9.5, 10.5]);
  });

  test('status ladder', () {
    final s = RiverNetApi.parseStations(sample).first;
    expect(s.statusFor(2.0), FloodStatus.normal);
    expect(s.statusFor(5.2), FloodStatus.alert);
    expect(s.statusFor(8.0), FloodStatus.minor);
    expect(s.statusFor(9.6), FloodStatus.major);
    expect(s.statusFor(10.7), FloodStatus.critical);
  });

  test('reads Highcharts-style and object-style points', () {
    expect(RiverNetApi.parseReadings('{"data":[[1764700000000,2.1],[1764700900000,2.2]]}').length, 2);
    expect(
        RiverNetApi.parseReadings('{"results":[{"date":"2026-12-03 06:00:00","value":"2.25"},'
                '{"date":"2026-12-03 06:15:00","value":"2.3"}]}')
            .last
            .level,
        2.3);
  });
}
