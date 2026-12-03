# Diya Alert

A Flutter app (Android and iOS) that watches the river gauges a person picks and warns them as the water rises:

| Stage | What the phone does |
|---|---|
| Normal | Nothing |
| Rising fast (optional) | Quiet note when a river below Alert is rising 0.3 m/hr or more |
| Alert | Normal notification: "be ready" |
| Minor flood | Warning with sound and vibration: "prepare to leave" |
| Major flood | Loud alarm that keeps ringing until opened, repeated every check |
| Critical | Full-screen alarm over the lock screen, with what to do, 117 and a "tell family I'm safe" button |

Each stage is announced once, when the river first reaches it. A drop to a lower stage sends one quiet update. Users can switch off Alert and Minor flood; Major and Critical are always on.

Thresholds per gauge come from RiverNet.lk (`api/overview/region-devices`).

## Run it

You need Flutter 3.27 or newer.

```bash
git clone https://github.com/dilshana-dasthakeer/diya-alert.git
cd diya-alert
flutter create . --platforms=android,ios --project-name diya_alert   # adds the platform folders; keeps the files already here
flutter pub get
flutter test
flutter run
```

### One Android change after `flutter create`

`flutter_local_notifications` needs core library desugaring. In `android/app/build.gradle.kts`:

```kotlin
android {
    compileSdk = 35
    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
```

The Android permissions (notifications, full-screen alarm, background checks, dialer/SMS/maps) are already in `android/app/src/main/AndroidManifest.xml`.

### Try it without live data

Settings → **Demo data** shows made-up readings, labelled "Demo data" on the home screen. **Send a test alert** shows what a notification looks like.

## Things to finish before release

1. **Confirm the readings endpoint with RiverNet.** The gauge list and thresholds are confirmed. The readings URL (`api/reports/river-level/chart/<deviceKey>`, in `lib/data/rivernet_api.dart`) is what rivernet.lk's own app calls, but it refused plain requests, so it likely needs extra parameters. The parser accepts the common chart formats, so usually only `readingsUrl()` needs changing. Ask Leecom Scada Systems (who run RiverNet) for permission and the documented API before publishing: the app depends on their service.
2. **Check `offset` and `constantValueToSubtractReadingFrom`.** `Station.normalise()` assumes level = (constant − raw) + offset. Confirm with RiverNet.
3. **Server push for reliability.** The phone checks every 15 minutes in the background (Android's minimum). iOS only runs background work when it chooses, and some Android brands kill background apps. For a safety app, add a small server that polls RiverNet every few minutes and sends pushes through Firebase Cloud Messaging; the same server can send SMS to people with no data. `lib/services/monitor.dart` has the alert rules to reuse there.
4. **Translations.** Only key words are in Sinhala and Tamil (`lib/l10n/strings.dart`); everything else falls back to English. Have a native speaker check and complete both.
5. **iOS critical alerts.** Ringing on silent needs Apple's Critical Alerts entitlement (apply to Apple). Until then iOS uses time-sensitive notifications.
6. **"Find a safe place"** opens a Google Maps search. Replace it with the official list of safety centres if DMC publishes one.

## Code map

```
lib/
  main.dart                 start-up, opens the right screen, handles taps on alarms
  app_state.dart            shared objects and colours
  models/station.dart       gauges, stages, readings, rise rate
  data/rivernet_api.dart    RiverNet API + demo data
  data/repository.dart      live data with offline fallback
  data/store.dart           settings and alert history on the phone
  services/monitor.dart     the alert rules + 15-minute background check
  services/notifications.dart  one channel per stage; alarm sound; full-screen intent
  screens/                  welcome, setup, home, detail, critical, settings
  widgets/common.dart       status chip, level bar, chart
test/parse_test.dart        tests using RiverNet's real response shape
```
