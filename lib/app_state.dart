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

/// Set by the bottom bar on Warnings, Safety and Settings: "go to this tab".
/// Home listens, so the bar looks and behaves the same on all four screens.
final ValueNotifier<int?> tabRequest = ValueNotifier<int?>(null);

class Palette {
  static const navy = Color(0xFF0F2A4A);
  static const text = Color(0xFF0F1B2D);
  static const muted = Color(0xFF4A5A70);
  static const line = Color(0xFFE1E7EF);
  static const bg = Color(0xFFF5F7FA);
  static const blue = Color(0xFF1D5FD1);
}
