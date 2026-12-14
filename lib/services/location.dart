import 'package:geolocator/geolocator.dart';

enum LocationOutcome { ok, serviceOff, denied, deniedForever, failed }

class LocationResult {
  final LocationOutcome outcome;
  final double? lat;
  final double? lon;
  const LocationResult(this.outcome, {this.lat, this.lon});
}

/// Asks Android for the phone's approximate location, once.
///
/// Only called when the person taps "Find gauges near me". The position is used
/// to rank gauges on screen and is never stored or sent anywhere.
Future<LocationResult> findMe() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return const LocationResult(LocationOutcome.serviceOff);
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.deniedForever) {
      return const LocationResult(LocationOutcome.deniedForever);
    }
    if (perm == LocationPermission.denied || perm == LocationPermission.unableToDetermine) {
      return const LocationResult(LocationOutcome.denied);
    }
    // Approximate is plenty: gauges are many kilometres apart.
    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.low,
        timeLimit: Duration(seconds: 20),
      ),
    );
    return LocationResult(LocationOutcome.ok, lat: pos.latitude, lon: pos.longitude);
  } catch (_) {
    return const LocationResult(LocationOutcome.failed);
  }
}

Future<void> openPhoneSettings() async {
  try {
    await Geolocator.openAppSettings();
  } catch (_) {}
}

/// Opens the phone's location (GPS) switch.
Future<void> openLocationSettings() async {
  try {
    await Geolocator.openLocationSettings();
  } catch (_) {}
}
