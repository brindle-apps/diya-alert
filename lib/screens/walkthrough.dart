import 'package:flutter/material.dart';

import '../app_state.dart';

/// Short pop-up introduction. Shown once on first run, and again from the
/// help icon on the home screen or from Settings.
Future<void> showWalkthrough(BuildContext context) => showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _WalkthroughDialog(),
    );

class _WalkthroughDialog extends StatefulWidget {
  const _WalkthroughDialog();

  @override
  State<_WalkthroughDialog> createState() => _WalkthroughDialogState();
}

class _WalkthroughDialogState extends State<_WalkthroughDialog> {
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

  void _finish() => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    final s = app.s;
    final last = _page == _icons.length - 1;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      child: SizedBox(
        height: 460,
        child: Column(children: [
          const SizedBox(height: 8),
          Expanded(
            child: PageView.builder(
              controller: _pages,
              itemCount: _icons.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (context, i) => Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  child: Column(children: [
                    Icon(_icons[i], size: 72, color: Palette.blue),
                    const SizedBox(height: 28),
                    Text(s.t('w${i + 1}t'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: Palette.text)),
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
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Row(children: [
              TextButton(onPressed: _finish, child: Text(s.t('wSkip'))),
              const Spacer(),
              FilledButton(
                onPressed: last
                    ? _finish
                    : () => _pages.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut),
                child: Text(s.t(last ? 'wStart' : 'wNext')),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
