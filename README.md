# Flood Alert

A Flutter app (Android and iOS) that watches the river gauges a person picks and warns them as the water rises.

River levels come from the **Disaster Management Centre (DMC)** bulletin "Islandwide Water Level & Rainfall Situation in Major Rivers", published on dmc.gov.lk several times a day. DMC publishes three flood levels per gauge (Alert, Minor flood, Major flood), so those are the stages the app uses:

| Stage | What the phone does |
|---|---|
| Normal | Nothing |
| Rising fast (optional) | Quiet note when a river below Alert is rising 0.3 m/hr or more |
| Alert | Normal notification: "be ready" |
| Minor flood | Warning with sound and vibration, repeated about every minute until opened: "prepare to leave" |
| Major flood | The phone's own alarm tone, repeated about every minute until opened, with a full "what to do now" screen (117, shelter search, "tell family I'm safe") |

Each stage is announced once, when the river first reaches it. A drop to a lower stage sends one quiet update (without sound during quiet hours) and stops the alarm. Users can switch off Alert and Minor flood; Major is always on.

Each alert starts with what to do, then the level, when it could reach the next stage, and the time of the reading. It can be read on the lock screen. Official DMC warnings that name a watched river are sent too: orange and red ones ring like an alarm, and a withdrawal stops them.

## How the data gets to the phone

```
DMC bulletin (PDF)  ->  GitHub Action every 30 min  ->  data/latest.json  ->  the app
                        scripts/dmc_fetch.py
```

The script downloads the newest PDF, reads the station table with `pdftotext`, converts feet to metres, and commits `data/latest.json` when there is a new bulletin. The app reads only that small JSON file.

**The repository must be public** for the app to read `data/latest.json` from `raw.githubusercontent.com` (all of it is public government data). If you prefer a private repo, publish the JSON somewhere else (for example GitHub Pages or any web host) and change `DmcApi.dataUrl` in `lib/data/dmc_api.dart`.

To fill `data/latest.json` for the first time, open the repo's **Actions** tab, choose **Update river data from DMC**, and press **Run workflow**.

## Run it

You need Flutter 3.44 or newer.

```bash
git clone https://github.com/brindle-apps/diya-alert.git
cd diya-alert
flutter create . --platforms=android,ios --project-name diya_alert   # adds the platform folders; keeps the files already here
flutter pub get
flutter test
flutter run
```

Parser tests: `python3 scripts/test_dmc_fetch.py`.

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

The Android permissions are already in `android/app/src/main/AndroidManifest.xml`.

### Try it without live data

Settings → **Demo data** shows made-up readings, labelled "Demo data" on the home screen. **Send a test alert** shows what a notification looks like.

## Known limits

1. **Readings are only as fresh as the bulletin.** DMC publishes about 4–5 bulletins a day, and each gives two readings (for example 8:00 and 9:00). The app can be hours behind a fast-rising river. Rise rate and "time to next level" use those two readings.
2. **The bulletin reader depends on DMC's layout.** It is tested against a real bulletin (`scripts/fixtures/`), including wrapped station names and a negative level. If DMC changes the layout the job refuses to publish (fewer than 10 stations) rather than publish bad data, and the workflow run shows as failed; `data/last_bulletin.txt` holds the raw text of the last bulletin to help fix it.
3. **No Critical stage.** DMC has no level above Major flood, and the app does not invent one.
4. **Server push for reliability.** The phone checks every 15 minutes in the background (Android's minimum). iOS only runs background work when it chooses, and some Android brands stop background apps. For a safety app, add a small server that sends pushes through Firebase Cloud Messaging as soon as a new bulletin appears; it can also send SMS to people with no data. `lib/services/monitor.dart` has the alert rules to reuse there.
5. **Translations.** Only key words are in Sinhala and Tamil (`lib/l10n/strings.dart`); the rest falls back to English. Have a native speaker check and complete both.
6. **iOS critical alerts.** Ringing on silent needs Apple's Critical Alerts entitlement. Until then iOS uses time-sensitive notifications.
7. **"Find a safe place"** opens a Google Maps search. Replace it with the official list of safety centres if DMC publishes one.
8. **DMC's terms.** The data is public, but check dmc.gov.lk for any terms on reuse and credit DMC in the app (it does on the welcome screen).

## Code map

```
scripts/dmc_fetch.py        downloads and reads the DMC bulletin -> data/latest.json
scripts/test_dmc_fetch.py   tests for the reader
scripts/fixtures/           a real bulletin used by the tests
data/last_bulletin.txt      raw text of the last bulletin (for debugging)
.github/workflows/dmc-data.yml   runs the script every 30 minutes
data/latest.json            created by the workflow
lib/
  main.dart                 start-up, opens the right screen, handles taps on alarms
  app_state.dart            shared objects and colours
  theme.dart                shapes, spacing and button/field styles used by every screen
  models/station.dart       gauges, stages, readings, rise rate
  data/dmc_api.dart         reads data/latest.json + demo data
  data/repository.dart      latest bulletin with offline fallback
  data/store.dart           settings and alert history on the phone
  services/monitor.dart     the alert rules + 15-minute background check
  services/alert_text.dart  wording of a flood alert
  services/notifications.dart  one channel per stage; alarm sound; full-screen intent
  screens/                  welcome, setup, home, detail, critical (action screen), settings
  services/home_widget.dart words for the Android home screen widget; FloodWidget.kt (android/) draws it
  services/app_update.dart  asks Google Play for a newer version; Home shows widgets/update_button.dart,
                            and the background check sends one notification per new version
  widgets/common.dart       cards, headings, status chip, level bar, chart
packages/play_version/      small Android plugin: asks Play for a newer version while the app is closed
test/parse_test.dart        tests for reading latest.json
test/alerts_test.dart       what each alert says and when it rings, repeats and stops
test/screens_test.dart      opens every screen in all three languages, light and dark, with large text
```
