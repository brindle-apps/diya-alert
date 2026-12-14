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

  void changed() => notifyListeners();
}

late AppState app;
final navigatorKey = GlobalKey<NavigatorState>();

/// Which tab the main screen shows: 0 Home, 1 Warnings, 2 Safety, 3 Settings.
/// The one bottom bar lives in MainShell and never moves; only the page above it changes.
final ValueNotifier<int> currentTab = ValueNotifier<int>(0);

/// Bumped when Settings asks for the guided tour; Home listens.
final ValueNotifier<int> tourRequest = ValueNotifier<int>(0);

class Palette {
  static const navy = Color(0xFF0F2A4A);
  static const text = Color(0xFF0F1B2D);
  static const muted = Color(0xFF4A5A70);
  static const line = Color(0xFFE1E7EF);
  static const bg = Color(0xFFF5F7FA);
  static const blue = Color(0xFF1D5FD1);
}
