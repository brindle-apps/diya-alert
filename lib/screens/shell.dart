import 'package:flutter/material.dart';

import '../app_state.dart';
import '../widgets/app_nav_bar.dart';
import 'home.dart';
import 'safety.dart';
import 'settings.dart';
import 'warnings.dart';

/// The main screen: one bottom bar that never moves, with Home, Warnings, Safety
/// and Settings switching above it. Nothing slides, so the bar stays exactly put.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  final _opened = <bool>[true, false, false, false];
  // Bumped each time a tab is picked, so Warnings and Settings show fresh data.
  final _fresh = <int>[0, 0, 0, 0];

  @override
  void initState() {
    super.initState();
    currentTab.value = 0;
    currentTab.addListener(_changed);
  }

  @override
  void dispose() {
    currentTab.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    final i = currentTab.value;
    setState(() {
      _opened[i] = true;
      if (i != 0) _fresh[i]++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final i = currentTab.value;
    Widget page(int n, Widget Function() make) =>
        _opened[n] ? KeyedSubtree(key: ValueKey('tab$n-${_fresh[n]}'), child: make()) : const SizedBox.shrink();
    return Scaffold(
      body: IndexedStack(index: i, children: [
        page(0, () => const HomeScreen()),
        page(1, () => const WarningsScreen()),
        page(2, () => const SafetyScreen()),
        page(3, () => const SettingsScreen()),
      ]),
      bottomNavigationBar: ListenableBuilder(
        listenable: app,
        builder: (context, _) => AppNavBar(key: navBarKey, selected: i, onSelect: (n) => currentTab.value = n),
      ),
    );
  }
}
