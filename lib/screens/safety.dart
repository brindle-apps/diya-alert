import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../models/station.dart';
import '../theme.dart';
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
    Widget group(String title, IconData icon, FloodStatus tone, List<String> keys) => Padding(
          padding: const EdgeInsets.only(bottom: Dim.gap),
          child: AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                IconBadge(icon, color: tone.ink, background: tone.chip),
                const SizedBox(width: 12),
                Expanded(child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
              ]),
              const SizedBox(height: 8),
              for (final k in keys)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(padding: const EdgeInsets.only(top: 2), child: Icon(Icons.check, size: 18, color: tone.ink)),
                    const SizedBox(width: 10),
                    Expanded(child: Text(s.t(k), style: const TextStyle(fontSize: 15, height: 1.45))),
                  ]),
                ),
            ]),
          ),
        );

    final (first, others) = (contacts.first, contacts.skip(1).toList());
    return Scaffold(
      appBar: AppBar(title: PageTitle(s.t('safety'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(Dim.page, 8, Dim.page, 24), children: [
        SectionTitle(s.t('contacts')),
        // The flood hotline is the number people need most, so it is the big red one.
        Material(
          color: Palette.sos,
          borderRadius: BorderRadius.circular(Dim.card),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _call(context, first.$2),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.t(first.$1),
                        style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600)),
                    Text(first.$2,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 36, height: 1.15, fontWeight: FontWeight.w800)),
                  ]),
                ),
                const CircleAvatar(
                    radius: 26, backgroundColor: Colors.white, child: Icon(Icons.call, color: Palette.sos, size: 26)),
              ]),
            ),
          ),
        ),
        const SizedBox(height: Dim.gap),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            for (final c in others) ...[
              if (c != others.first) const Divider(indent: 16),
              ListTile(
                minVerticalPadding: 12,
                title: Text(s.t(c.$1)),
                subtitle: Text(c.$2 == '0112136222' ? '011 213 6222' : c.$2,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Palette.text)),
                trailing: IconBadge(Icons.call, color: FloodStatus.normal.ink, background: FloodStatus.normal.chip),
                onTap: () => _call(context, c.$2),
              ),
            ],
          ]),
        ),
        const SizedBox(height: Dim.section),
        group(s.t('before'), Icons.backpack_outlined, FloodStatus.normal, ['b1', 'b2', 'b3']),
        group(s.t('during'), Icons.flood_outlined, FloodStatus.major, ['d1', 'd2', 'd3']),
        group(s.t('after'), Icons.home_outlined, FloodStatus.alert, ['a1', 'a2', 'a3']),
      ]),
    );
  }
}
