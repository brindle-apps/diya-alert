import 'dart:math' as math;

import '../data/gauge_locations.dart';
import '../models/station.dart';

/// A gauge and how far it is from the person, in a straight line.
class NearbyGauge {
  final Station station;
  final double km;
  const NearbyGauge(this.station, this.km);
}

/// Straight-line distance between two points on the Earth, in kilometres (haversine).
double distanceKm(double lat1, double lon1, double lat2, double lon2) {
  const r = 6371.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLon = rad(lon2 - lon1);
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.sin(dLon / 2) * math.sin(dLon / 2);
  return 2 * r * math.asin(math.min(1.0, math.sqrt(a)));
}

/// The gauges closest to ([lat], [lon]), nearest first.
///
/// Only gauges with a known location are considered. Gauges further than [maxKm]
/// are left out, so someone far from every gauge gets an empty list instead of a
/// misleading suggestion. [locations] can be replaced in tests.
List<NearbyGauge> nearestGauges(
  double lat,
  double lon,
  List<Station> stations, {
  int limit = 5,
  double maxKm = 60,
  Map<String, GeoPoint> locations = kGaugeLocations,
}) {
  final found = <NearbyGauge>[];
  for (final st in stations) {
    final at = locations[st.deviceKey];
    if (at == null) continue;
    final km = distanceKm(lat, lon, at.lat, at.lon);
    if (km <= maxKm) found.add(NearbyGauge(st, km));
  }
  found.sort((a, b) => a.km.compareTo(b.km));
  return found.take(limit).toList();
}

/// "850 m", "4.2 km" or "27 km", whichever reads best.
String formatDistance(double km) {
  if (km < 0.95) return '${(km * 100).round() * 10} m';
  if (km < 10) return '${km.toStringAsFixed(1)} km';
  return '${km.round()} km';
}
