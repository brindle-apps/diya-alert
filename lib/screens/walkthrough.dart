import 'package:flutter/material.dart';

import '../app_state.dart';

/// Short introduction. Shown once on first run, and again from Settings.
class WalkthroughScreen extends StatefulWidget {
  final bool firstRun;
  const WalkthroughScreen({super.key, this.firstRun = false});

  @override
  State<WalkthroughScreen> createState() => _WalkthroughScreenState();
}

class _WalkthroughScreenState extends State<WalkthroughScreen> {
  static const _icons = [
    Icons.add_location_alt_outlined,
    Icons.water,
    Icons.notifications_active_outlined,
    Icons.health_and_safety_outlined,
  ];

  final _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (widget.firstRun) {
      await app.store.setWalkthroughSeen();
      app.changed();
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = app.s;
    final last = _page == _icons.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(onPressed: _finish, child: Text(s.t('wSkip'))),
          ),
          Expanded(
            child: PageView.builder(
              controller: _pages,
              itemCount: _icons.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (context, i) => Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Column(children: [
                    Icon(_icons[i], size: 96, color: Palette.blue),
                    const SizedBox(height: 28),
                    Text(s.t('w${i + 1}t'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: Palette.text)),
                    const SizedBox(height: 14),
                    Text(s.t('w${i + 1}b'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 16, height: 1.5, color: Palette.muted)),
                  ]),
                ),
              ),
            ),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < _icons.length; i++)
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(shape: BoxShape.circle, color: i == _page ? Palette.blue : Palette.line),
              ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            child: FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              onPressed: last
                  ? _finish
                  : () => _pages.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut),
              child: Text(s.t(last ? 'wStart' : 'wNext')),
            ),
          ),
        ]),
      ),
    );
  }
}
