import 'package:flutter/material.dart';

import 'data/repository.dart';
import 'data/store.dart';
import 'l10n/strings.dart';

/// Shared app objects. Kept deliberately simple: one instance, set in main().
class AppState extends ChangeNotifier {
  final Store store;
  final Repository repo;
  AppState(this.store) : repo = Repository(store);

  S get s => S(store.language ?? 'en');

  Future<void> setLanguage(String code) async {
    await store.setLanguage(code);
    notifyListeners();
  }

  Future<void> setThemeMode(String mode) async {
    await store.setThemeMode(mode);
    notifyListeners();
  }

  void changed() => notifyListeners();
}

late AppState app;
final navigatorKey = GlobalKey<NavigatorState>();

/// Which tab the main screen shows: 0 Home, 1 Warnings, 2 Safety, 3 Settings.
/// The one bottom bar lives in MainShell and never moves; only the page above it changes.
final ValueNotifier<int> currentTab = ValueNotifier<int>(0);

/// Bumped when Settings asks for the guided tour; Home listens.
final ValueNotifier<int> tourRequest = ValueNotifier<int>(0);

/// Bumped when someone taps the "Update available" notification; Home listens.
final ValueNotifier<int> updateRequest = ValueNotifier<int>(0);

/// App colours. They follow the phone's light/dark setting: [dark] is set from the system
/// (see DiyaApp) and every screen is rebuilt when it changes.
class Palette {
  static bool dark = false;
  static Color _c(int light, int darkV) => Color(dark ? darkV : light);

  /// Welcome screen background; the same in both modes.
  static const navy = Color(0xFF01579B); // deep sky blue, behind white text
  static Color get text => _c(0xFF0F1B2D, 0xFFE8EEF6);
  static Color get muted => _c(0xFF4A5A70, 0xFFA9B7CA);
  static Color get line => _c(0xFFE1E7EF, 0xFF2A3A52);
  static Color get bg => _c(0xFFF5F7FA, 0xFF0B1320);
  static Color get card => _c(0xFFFFFFFF, 0xFF162234);
  /// Outline of buttons and text fields: stronger than [line] so controls stand out.
  static Color get edge => _c(0xFF7B8AA0, 0xFF6B7D97);
  /// Pale blue behind icons and the selected tab.
  static Color get tint => _c(0xFFE1F3FD, 0xFF173A52);
  /// Sheets, dialogs and the tour note: one step above [card] so they stand out in dark mode.
  static Color get raised => _c(0xFFFFFFFF, 0xFF203048);
  static Color get blue => _c(0xFF0270B0, 0xFF81D4FA);
  /// Fill of every main button (Save, Next, Try again). White text on it.
  static Color get action => _c(0xFF0277BD, 0xFF0277BD);
  /// Emergency actions (SOS, call 117) and "I am safe". White text on both, in light and dark.
  static const sos = Color(0xFFB3261E);
  static const safe = Color(0xFF1E6B45);
  /// Pale fill under chart lines.
  static Color get chartFill => _c(0xFFD6EFFC, 0xFF1C425E);
}
