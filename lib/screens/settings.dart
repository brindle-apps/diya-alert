import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models/station.dart';
import '../services/notifications.dart';
import 'setup.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final _family = TextEditingController(text: app.store.familyNumbers.join(', '));

  @override
  void dispose() {
    _family.dispose();
    super.dispose();
  }

  Widget _group(List<Widget> children) => Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Palette.line)),
        child: Column(children: children),
      );

  Widget _stage(FloodStatus st, String sub, bool? value, ValueChanged<bool>? onChanged) => ListTile(
        leading: Container(
            width: 10,
            height: 40,
            decoration: BoxDecoration(color: st.strong, borderRadius: BorderRadius.circular(5))),
        title: Text(app.s.status(st), style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(sub),
        trailing: value == null
            ? const Text('Always on', style: TextStyle(fontSize: 12, color: Palette.muted, fontWeight: FontWeight.w600))
            : Switch(value: value, onChanged: onChanged),
      );

  Future<void> _test(FloodStatus stage) async {
    final all = await app.repo.watchedStations();
    if (all.isEmpty) {
      _say('Pick at least one river first.');
      return;
    }
    if (!await Notifier.enabled()) {
      await Notifier.requestPermissions();
      if (!await Notifier.enabled()) {
        _say('Notifications are switched off for Flood Alert. Turn them on in your phone Settings > Apps > Flood Alert > Notifications.');
        return;
      }
    }
    final river = all.first.river;
    final text = switch (stage) {
      FloodStatus.minor => ('Minor flood warning · $river', 'TEST: this is how a Minor flood warning looks and sounds.'),
      FloodStatus.major => ('MAJOR FLOOD · $river', 'TEST: this is how a Major flood alarm looks. It rings until you open it.'),
      _ => ('Alert level · $river', 'TEST: this is how an Alert-level notification looks.'),
    };
    await Notifier.flood(station: all.first, status: stage, title: text.$1, body: text.$2);
    _say('Test sent. Pull down your notification bar to see it.');
  }

  void _say(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m), duration: const Duration(seconds: 6)));
  }

  @override
  Widget build(BuildContext context) {
    final store = app.store;
    final s = app.s;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('settings'), style: const TextStyle(fontWeight: FontWeight.w700))),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 14),
          child: Text('Warnings get louder as the river gets more dangerous. Major flood always rings.',
              style: TextStyle(color: Palette.muted, height: 1.5)),
        ),
        _group([
          _stage(FloodStatus.alert, 'Normal notification', store.notifyAlert, (v) async {
            await store.setNotifyAlert(v);
            setState(() {});
          }),
          _stage(FloodStatus.minor, 'Warning sound + vibration', store.notifyMinor, (v) async {
            await store.setNotifyMinor(v);
            setState(() {});
          }),
          _stage(FloodStatus.major, 'Loud alarm + action screen, repeats until opened', null, null),
          
        ]),
        _group([
          SwitchListTile(
            title: const Text('Early warning', style: TextStyle(fontWeight: FontWeight.w600)),
            subtitle: const Text('Tell me when a river is rising fast, before it reaches Alert'),
            value: store.earlyWarning,
            onChanged: (v) async {
              await store.setEarlyWarning(v);
              setState(() {});
            },
          ),
          ListTile(
            title: Text(s.t('addRiver'), style: const TextStyle(fontWeight: FontWeight.w600)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SetupScreen())),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
            child: TextField(
              controller: _family,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Family phone numbers',
                helperText: "Get your \"I'm safe\" message. Separate with commas.",
              ),
              onChanged: (v) => store.setFamilyNumbers(
                  v.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList()),
            ),
          ),
        ]),
        _group([
          ListTile(
            title: const Text('Language', style: TextStyle(fontWeight: FontWeight.w600)),
            trailing: SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'si', label: Text('සිං')),
                ButtonSegment(value: 'ta', label: Text('த')),
                ButtonSegment(value: 'en', label: Text('EN')),
              ],
              selected: {store.language ?? 'en'},
              onSelectionChanged: (v) async {
                await app.setLanguage(v.first);
                setState(() {});
              },
            ),
          ),
          SwitchListTile(
            title: const Text('Demo data', style: TextStyle(fontWeight: FontWeight.w600)),
            subtitle: const Text('Show made-up readings to try the app. Turn off for real alerts.'),
            value: store.demoMode,
            onChanged: (v) async {
              await store.setDemoMode(v);
              setState(() {});
            },
          ),
        ]),
        const Padding(
          padding: EdgeInsets.only(top: 4, bottom: 4),
          child: Text('Send a test alert', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        Wrap(spacing: 8, children: [
          OutlinedButton(onPressed: () => _test(FloodStatus.alert), child: const Text('Alert')),
          OutlinedButton(onPressed: () => _test(FloodStatus.minor), child: const Text('Minor')),
          OutlinedButton(onPressed: () => _test(FloodStatus.major), child: const Text('Major')),
        ]),
      ]),
    );
  }
}
