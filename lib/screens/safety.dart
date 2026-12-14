import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../widgets/app_nav_bar.dart';
import '../widgets/common.dart';

/// Emergency numbers (tap to call) and a short before / during / after checklist.
/// Works offline: nothing here needs the network.
class SafetyScreen extends StatelessWidget {
  const SafetyScreen({super.key});

  Future<void> _call(BuildContext context, String number) async {
    final ok = await launchUrl(Uri.parse('tel:$number'));
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(app.s.t('cantOpen'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = app.s;
    const contacts = [
      ('cDmc', '117'),
      ('cPolice', '119'),
      ('cAmb', '1990'),
      ('cFire', '110'),
      ('cDmcOff', '0112136222'),
    ];
    Widget group(String title, List<String> keys) => Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
              color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Palette.line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            for (final k in keys)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Icon(Icons.check_circle_outline, size: 18, color: Palette.muted)),
                  const SizedBox(width: 10),
                  Expanded(child: Text(s.t(k), style: const TextStyle(height: 1.4))),
                ]),
              ),
          ]),
        );

    return Scaffold(
      appBar: AppBar(title: Text(s.t('safety'), style: const TextStyle(fontWeight: FontWeight.w700))),
      bottomNavigationBar: AppNavBar(selected: 2, onSelect: (i) => goToTab(context, i)),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
        Text(s.t('contacts'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        for (final c in contacts)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Palette.line)),
              child: ListTile(
                minVerticalPadding: 12,
                title: Text(s.t(c.$1), style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(c.$2 == '0112136222' ? '011 213 6222' : c.$2),
                trailing: const Icon(Icons.call, color: Color(0xFF1E6B45)),
                onTap: () => _call(context, c.$2),
              ),
            ),
          ),
        const SizedBox(height: 10),
        group(s.t('before'), ['b1', 'b2', 'b3']),
        group(s.t('during'), ['d1', 'd2', 'd3']),
        group(s.t('after'), ['a1', 'a2', 'a3']),
      ]),
    );
  }
}
