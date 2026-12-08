import 'package:flutter/material.dart';

import 'app_state.dart';
import 'data/store.dart';
import 'models/station.dart';
import 'screens/alert_page.dart';
import 'screens/critical.dart';
import 'screens/safety.dart';
import 'screens/warnings.dart';
import 'screens/home.dart';
import 'screens/setup.dart';
import 'screens/walkthrough.dart';
import 'screens/welcome.dart';
import 'services/monitor.dart';
import 'services/notifications.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  app = AppState(await Store.open());
  await Notifier.init(onTap: openFromNotification);
  if (app.store.watched.isNotEmpty) {
    await Monitor.schedule();
  }
  final launch = await Notifier.plugin.getNotificationAppLaunchDetails();
  runApp(const DiyaApp());
  if (launch?.didNotificationLaunchApp ?? false) {
    WidgetsBinding.instance.addPostFrameCallback((_) => openFromNotification(launch!.notificationResponse?.payload));
  }
}

/// Payload is "<status>|<deviceKey>". Major and Critical open the full-screen action page.
void openFromNotification(String? payload, [String? actionId]) {
  if (payload == null) return;
  final parts = payload.split('|');
  if (parts.length != 2) return;
  if (parts[0] == 'warning') {
    navigatorKey.currentState?.push(MaterialPageRoute(builder: (_) => const WarningsScreen()));
    return;
  }
  if (parts[0] == 'followup') {
    Notifier.acknowledge(parts[1]);
    if (actionId == 'safe') {
      app.store.p.setString('safe_${parts[1]}', DateTime.now().toIso8601String());
    } else {
      navigatorKey.currentState?.push(MaterialPageRoute(builder: (_) => const SafetyScreen()));
    }
    return;
  }
  Notifier.acknowledge(parts[1]); // opening or confirming the alert stops the repeating alarm
  app.store.p.setString('ack_${parts[1]}', parts[0]); // remember which stage was seen
  app.store.p.setString('ack_time_${parts[1]}', DateTime.now().toIso8601String());
  if (parts[0] == 'major' || parts[0] == 'critical') {
    navigatorKey.currentState?.push(MaterialPageRoute(builder: (_) => CriticalScreen(deviceKey: parts[1])));
  } else if (parts[0] == 'alert' || parts[0] == 'minor') {
    navigatorKey.currentState?.push(MaterialPageRoute(
        builder: (_) => AlertPage(status: FloodStatusX.fromName(parts[0]), deviceKey: parts[1])));
  }
}

class DiyaApp extends StatelessWidget {
  const DiyaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final Widget start = app.store.language == null
            ? const WelcomeScreen()
            : app.store.watched.isNotEmpty
                ? const HomeScreen()
                : app.store.walkthroughSeen
                    ? const SetupScreen(firstRun: true)
                    : const WalkthroughScreen(firstRun: true);
        return MaterialApp(
          title: 'Flood Alert',
          debugShowCheckedModeBanner: false,
          navigatorKey: navigatorKey,
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: Palette.blue, surface: Palette.bg),
            scaffoldBackgroundColor: Palette.bg,
            useMaterial3: true,
            appBarTheme: const AppBarTheme(backgroundColor: Palette.bg, foregroundColor: Palette.text, elevation: 0),
          ),
          home: start,
        );
      },
    );
  }
}
