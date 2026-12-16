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
    final items = <(IconData, IconData, String)>[
      (Icons.home_outlined, Icons.home, s.t('navHome')),
      (Icons.campaign_outlined, Icons.campaign, s.t('navWarnings')),
      (Icons.health_and_safety_outlined, Icons.health_and_safety, s.t('navSafety')),
      (Icons.settings_outlined, Icons.settings, s.t('navSettings')),
    ];
    final pill = Theme.of(context).colorScheme.secondaryContainer;
    // A soft shadow above the bar so it reads as separate from the page.
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Palette.card,
        boxShadow: [BoxShadow(color: Color(Palette.dark ? 0x66000000 : 0x26000000), blurRadius: 14, offset: const Offset(0, -3))],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 10, 4, 10),
          // Icons are pinned to the top of each cell, so they line up even when one
          // label wraps to two lines (common in Sinhala and Tamil).
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var i = 0; i < items.length; i++)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: i == selected,
                  label: items[i].$3,
                  child: ExcludeSemantics(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        if (i != selected) onSelect(i);
                      },
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Container(
                          width: 64,
                          height: 32,
                          decoration: BoxDecoration(
                            color: i == selected ? pill : Colors.transparent,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Icon(i == selected ? items[i].$2 : items[i].$1, color: Palette.text),
                        ),
                        const SizedBox(height: 4),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Text(
                            items[i].$3,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.25,
                              color: Palette.text,
                              fontWeight: i == selected ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}
