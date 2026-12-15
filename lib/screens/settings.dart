import 'package:flutter/material.dart';
import 'package:flutter_native_contact_picker/flutter_native_contact_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../config.dart';
import '../data/store.dart';
import '../models/station.dart';
import '../services/notifications.dart';
import '../services/phone_numbers.dart';
import 'setup.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _typed = TextEditingController();
  final _picker = FlutterNativeContactPicker();

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  Future<void> _saveNumber(String raw) async {
    final before = app.store.familyNumbers;
    final after = PhoneNumbers.add(before, raw);
    if (after.length == before.length) {
      if (mounted) {
        final dup = PhoneNumbers.clean(raw) != null;
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(app.s.t(dup ? 'familyDup' : 'familyBad'))));
      }
      return;
    }
    await app.store.setFamilyNumbers(after);
    if (mounted) setState(() {});
  }

  Future<void> _fromContacts() async {
    try {
      final c = await _picker.selectPhoneNumber();
      final n = c?.selectedPhoneNumber;
      if (n != null) await _saveNumber(n);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(app.s.t('familyBad'))));
      }
    }
  }

  Future<void> _typeNumber() async {
    final s = app.s;
    _typed.clear();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.t('familyType')),
        content: TextField(
          controller: _typed,
          autofocus: true,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(hintText: '07X XXX XXXX'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.t('cancel'))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.t('familyAdd'))),
        ],
      ),
    );
    if (ok == true) await _saveNumber(_typed.text);
  }

  Widget _familyBlock() {
    final s = app.s;
    final nums = app.store.familyNumbers;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s.t('familyLabel'), style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        Text(s.t('familyHelp'), style: TextStyle(color: Palette.muted, fontSize: 13)),
        const SizedBox(height: 8),
        if (nums.isNotEmpty)
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final n in nums)
              InputChip(
                label: Text(n),
                onDeleted: () async {
                  await app.store.setFamilyNumbers([...nums]..remove(n));
                  if (mounted) setState(() {});
                },
              ),
          ]),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(
              onPressed: _fromContacts, icon: const Icon(Icons.contacts_outlined), label: Text(s.t('familyContacts'))),
          OutlinedButton.icon(onPressed: _typeNumber, icon: const Icon(Icons.add), label: Text(s.t('familyType'))),
        ]),
      ]),
    );
  }

  Widget _group(List<Widget> children) => Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
            color: Palette.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: Palette.line)),
        child: Column(children: children),
      );

  Widget _stage(FloodStatus st, String sub, bool? value, ValueChanged<bool>? onChanged) => ListTile(
        leading: Container(
            width: 10,
            height: 40,
            decoration: BoxDecoration(color: st.strong, borderRadius: BorderRadius.circular(5))),
        title: Text(app.s.status(st), style: const TextStyle(fontWeight: FontWeight.w700)),
        // "Always on" sits under the text, not beside it: with large phone fonts a side label
        // squeezed the words into a narrow column.
        subtitle: value == null
            ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(sub),
                const SizedBox(height: 2),
                Text(app.s.t('alwaysOn'),
                    style: TextStyle(color: Palette.blue, fontWeight: FontWeight.w700)),
              ])
            : Text(sub),
        trailing: value == null ? null : Switch(value: value, onChanged: onChanged),
      );

  Future<void> _test(FloodStatus stage) async {
    final all = await app.repo.watchedStations();
    if (all.isEmpty) {
      _say(app.s.t('pickRiverFirst'));
      return;
    }
    if (!await Notifier.enabled()) {
      await Notifier.requestPermissions();
      if (!await Notifier.enabled()) {
        _say(app.s.t('notifOff'));
        return;
      }
    }
    final river = all.first.river;
    final text = switch (stage) {
      FloodStatus.minor => ('TEST · Minor flood warning · $river', 'TEST: this is how a Minor flood warning looks and sounds.'),
      FloodStatus.major => ('TEST · MAJOR FLOOD · $river', 'TEST: this is how a Major flood alarm looks. It rings until you open it.'),
      _ => ('TEST · Alert level · $river', 'TEST: this is how an Alert-level notification looks.'),
    };
    await Notifier.flood(station: all.first, status: stage, title: text.$1, body: text.$2, okLabel: app.s.t('ok'));
    _say(app.s.t('testSent'));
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
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Text(s.t('settingsIntro'), style: TextStyle(color: Palette.muted, height: 1.5)),
        ),
        _group([
          _stage(FloodStatus.alert, s.t('stageAlertSub'), store.notifyAlert, (v) async {
            await store.setNotifyAlert(v);
            setState(() {});
          }),
          _stage(FloodStatus.minor, s.t('stageMinorSub'), store.notifyMinor, (v) async {
            await store.setNotifyMinor(v);
            setState(() {});
          }),
          _stage(FloodStatus.major, s.t('stageMajorSub'), null, null),
          
        ]),
        _group([
          SwitchListTile(
            title: Text(s.t('earlyTitle'), style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(s.t('earlySub')),
            value: store.earlyWarning,
            onChanged: (v) async {
              await store.setEarlyWarning(v);
              setState(() {});
            },
          ),
          SwitchListTile(
            title: Text(s.t('quietTitle'), style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(s.t('quietSub')),
            value: store.quietOn,
            onChanged: (v) async {
              await store.setQuietOn(v);
              setState(() {});
            },
          ),
          if (store.quietOn)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Row(children: [
                Text('${s.t('quietFrom')} '),
                DropdownButton<int>(
                  value: store.quietFrom,
                  items: [for (var h = 0; h < 24; h++) DropdownMenuItem(value: h, child: Text('${h.toString().padLeft(2, '0')}:00'))],
                  onChanged: (v) async {
                    await store.setQuiet(v!, store.quietTo);
                    setState(() {});
                  },
                ),
                const SizedBox(width: 16),
                Text('${s.t('quietTo')} '),
                DropdownButton<int>(
                  value: store.quietTo,
                  items: [for (var h = 0; h < 24; h++) DropdownMenuItem(value: h, child: Text('${h.toString().padLeft(2, '0')}:00'))],
                  onChanged: (v) async {
                    await store.setQuiet(store.quietFrom, v!);
                    setState(() {});
                  },
                ),
              ]),
            ),
          ListTile(
            title: Text(s.t('addRiver'), style: const TextStyle(fontWeight: FontWeight.w600)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SetupScreen())),
          ),
          _familyBlock(),
        ]),
        _group([
          ListTile(
            title: Text(s.t('language'), style: const TextStyle(fontWeight: FontWeight.w600)),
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
          if (kShowDemo)
          SwitchListTile(
            title: Text(s.t('demo'), style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(s.t('demoSub')),
            value: store.demoMode,
            onChanged: (v) async {
              await store.setDemoMode(v);
              setState(() {});
            },
          ),
          if (store.demoMode)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.t('demoStage'), style: TextStyle(color: Palette.muted, fontSize: 13)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final st in const [FloodStatus.normal, FloodStatus.alert, FloodStatus.minor, FloodStatus.major])
                    ChoiceChip(
                      label: Text(s.status(st)),
                      selected: store.demoStage == st.name,
                      onSelected: (_) async {
                        await store.setDemoStage(st.name);
                        setState(() {});
                      },
                    ),
                ]),
              ]),
            ),
        ]),
        _group([
          ListTile(
            title: Text(s.t('howTo'), style: const TextStyle(fontWeight: FontWeight.w600)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              currentTab.value = 0;
              tourRequest.value++;
            },
          ),
          ListTile(
            title: Text(s.t('privacyPolicy'), style: const TextStyle(fontWeight: FontWeight.w600)),
            trailing: const Icon(Icons.open_in_new, size: 20),
            onTap: () => launchUrl(Uri.parse(kPrivacyUrl), mode: LaunchMode.externalApplication),
          ),
          ListTile(
            title: Text(s.t('dataSource'), style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: const Text('Disaster Management Centre (dmc.gov.lk)'),
            trailing: const Icon(Icons.open_in_new, size: 20),
            onTap: () => launchUrl(Uri.parse(kDmcUrl), mode: LaunchMode.externalApplication),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 4),
          child: Text(s.t('sendTest'), style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
        Wrap(spacing: 8, children: [
          OutlinedButton(onPressed: () => _test(FloodStatus.alert), child: Text(s.status(FloodStatus.alert))),
          OutlinedButton(onPressed: () => _test(FloodStatus.minor), child: Text(s.status(FloodStatus.minor))),
          OutlinedButton(onPressed: () => _test(FloodStatus.major), child: Text(s.status(FloodStatus.major))),
        ]),
      ]),
    );
  }
}
