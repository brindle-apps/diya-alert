import 'package:diya_alert/data/gauge_locations.dart';
import 'package:diya_alert/models/station.dart';
import 'package:diya_alert/services/nearby.dart';
import 'package:flutter_test/flutter_test.dart';

Station gauge(String key, String river, String place) => Station.fromDmc({
      'key': key,
      'river': river,
      'station': place,
      'alert': 3.0,
      'minor': 4.0,
      'major': 5.0,
    });

final stations = [
  gauge('kelani_ganga_nagalagam_street', 'Kelani Ganga', 'Nagalagam Street'),
  gauge('kelani_ganga_hanwella', 'Kelani Ganga', 'Hanwella'),
  gauge('mahaweli_ganga_peradeniya', 'Mahaweli Ganga', 'Peradeniya'),
  gauge('gin_ganga_baddegama', 'Gin Ganga', 'Baddegama'),
  // In the app's data but with no known location: must never be suggested.
  gauge('deduru_oya_moragaswewa', 'Deduru Oya', 'Moragaswewa'),
];

void main() {
  test('distance: one degree of longitude on the equator is about 111 km', () {
    expect(distanceKm(0, 0, 0, 1), closeTo(111.19, 0.05));
  });

  test('distance to the same point is zero', () {
    expect(distanceKm(7.2675, 80.6083, 7.2675, 80.6083), 0);
  });

  test('Colombo Fort: Nagalagam Street first, then Hanwella', () {
    final r = nearestGauges(6.9344, 79.8428, stations);
    expect(r.first.station.deviceKey, 'kelani_ganga_nagalagam_street');
    expect(r.first.km, closeTo(4.7, 0.3));
    expect(r[1].station.deviceKey, 'kelani_ganga_hanwella');
    expect(r[1].km, closeTo(26.3, 0.5));
  });

  test('Kandy: Peradeniya is the nearest gauge', () {
    final r = nearestGauges(7.2906, 80.6337, stations);
    expect(r.first.station.deviceKey, 'mahaweli_ganga_peradeniya');
    expect(r.first.km, closeTo(3.8, 0.3));
  });

  test('results are sorted nearest first and respect the limit', () {
    final r = nearestGauges(6.9344, 79.8428, stations, limit: 2, maxKm: 500);
    expect(r.length, 2);
    expect(r[0].km, lessThan(r[1].km));
  });

  test('a gauge with no known location is never suggested', () {
    final r = nearestGauges(8.0, 80.0, stations, maxKm: 5000);
    expect(r.any((n) => n.station.deviceKey == 'deduru_oya_moragaswewa'), isFalse);
  });

  test('far from every gauge gives an empty list, not a misleading one', () {
    // Jaffna is well over 60 km from the nearest gauge.
    expect(nearestGauges(9.6615, 80.0255, stations), isEmpty);
  });

  test('distance wording', () {
    expect(formatDistance(0.85), '850 m');
    expect(formatDistance(4.2), '4.2 km');
    expect(formatDistance(27.4), '27 km');
  });

  test('every known gauge location is inside Sri Lanka', () {
    expect(kGaugeLocations, isNotEmpty);
    kGaugeLocations.forEach((key, p) {
      expect(p.lat, inInclusiveRange(5.8, 9.9), reason: key);
      expect(p.lon, inInclusiveRange(79.4, 82.0), reason: key);
    });
  });
}
