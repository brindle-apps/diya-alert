import 'package:flutter/material.dart';

import '../app_state.dart';

/// The bottom bar. One copy, owned by MainShell.
/// [selected] is the tab for the current screen: 0 Home, 1 Warnings, 2 Safety, 3 Settings.
/// The guided tour points at the bar through this key.
final navBarKey = GlobalKey();

class AppNavBar extends StatelessWidget {
  final int selected;
  final ValueChanged<int> onSelect;
  const AppNavBar({super.key, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final s = app.s;
    // A soft shadow above the bar so it reads as separate from the page.
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Palette.card,
        boxShadow: [BoxShadow(color: Color(Palette.dark ? 0x66000000 : 0x26000000), blurRadius: 14, offset: const Offset(0, -3))],
      ),
      child: NavigationBar(
      backgroundColor: Palette.card,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      selectedIndex: selected,
      onDestinationSelected: (i) {
        if (i != selected) onSelect(i);
      },
      destinations: [
        NavigationDestination(
            icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home), label: s.t('navHome')),
        NavigationDestination(
            icon: const Icon(Icons.campaign_outlined), selectedIcon: const Icon(Icons.campaign), label: s.t('navWarnings')),
        NavigationDestination(
            icon: const Icon(Icons.health_and_safety_outlined),
            selectedIcon: const Icon(Icons.health_and_safety),
            label: s.t('navSafety')),
        NavigationDestination(
            icon: const Icon(Icons.settings_outlined), selectedIcon: const Icon(Icons.settings), label: s.t('navSettings')),
      ],
      ),
    );
  }
}
