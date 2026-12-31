import 'package:flutter/material.dart';
import 'package:flutter_native_contact_picker/flutter_native_contact_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../config.dart';
import '../data/store.dart';
import '../models/station.dart';
import '../services/notifications.dart';
import '../services/phone_numbers.dart';
import '../theme.dart';
import '../widgets/common.dart';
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
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const IconBadge(Icons.family_restroom),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.t('familyLabel'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(s.t('familyHelp'), style: TextStyle(fontSize: 14, height: 1.4, color: Palette.muted)),
            ]),
          ),
        ]),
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
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          OutlinedButton.icon(
              onPressed: _fromContacts, icon: const Icon(Icons.contacts_outlined), label: Text(s.t('familyContacts'))),
          const SizedBox(height: 8),
          OutlinedButton.icon(onPressed: _typeNumber, icon: const Icon(Icons.add), label: Text(s.t('familyType'))),
        ]),
      ]),
    );
  }

  Widget _group(List<Widget> children) => Padding(
        padding: const EdgeInsets.only(bottom: Dim.section),
        child: AppCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            for (var i = 0; i < children.length; i++) ...[if (i > 0) const Divider(), children[i]],
          ]),
        ),
      );

  Widget _stage(FloodStatus st, String sub, bool? value, ValueChanged<bool>? onChanged) => ListTile(
        leading: IconBadge(
            switch (st) {
              FloodStatus.alert => Icons.notifications_none,
              FloodStatus.minor => Icons.notifications_active_outlined,
              _ => Icons.campaign_outlined,
            },
            color: st.onChip,
            background: st.chip),
        title: Text(app.s.status(st), style: const TextStyle(fontWeight: FontWeight.w700)),
        // "Always on" sits under the text, not beside it: with large phone fonts a side label
        // squeezed the words into a narrow column.
        subtitle: value == null
            ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(sub),
                const SizedBox(height: 4),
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
    Widget hour(String label, int value, Future<void> Function(int) save) =>
        Row(mainAxisSize: MainAxisSize.min, children: [
          Text('$label  '),
          DropdownButton<int>(
            value: value,
            items: [for (var h = 0; h < 24; h++) DropdownMenuItem(value: h, child: Text('${h.toString().padLeft(2, '0')}:00'))],
            onChanged: (v) async {
              await save(v!);
              setState(() {});
            },
          ),
        ]);
    final languages = SegmentedButton<String>(
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(value: 'si', label: Text('සිංහල')),
        ButtonSegment(value: 'ta', label: Text('தமிழ்')),
        ButtonSegment(value: 'en', label: Text('English')),
      ],
      selected: {store.language ?? 'en'},
      onSelectionChanged: (v) async {
        await app.setLanguage(v.first);
        setState(() {});
      },
    );

    return Scaffold(
      appBar: AppBar(title: PageTitle(s.t('settings'))),
      body: ListView(padding: Dim.pagePadding, children: [
        SectionTitle(s.t('language')),
        SizedBox(width: double.infinity, child: languages),
        const SizedBox(height: Dim.section),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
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
        SectionTitle(s.t('sendTest')),
        // Three equal buttons in one row, whatever the language.
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final st in const [FloodStatus.alert, FloodStatus.minor, FloodStatus.major]) ...[
              if (st != FloodStatus.alert) const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: st.onChip,
                    backgroundColor: st.chip,
                    side: BorderSide(color: st.strong),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                  ),
                  onPressed: () => _test(st),
                  child: Column(children: [
                    const Icon(Icons.volume_up_outlined, size: 24),
                    const SizedBox(height: 4),
                    Text(s.status(st), textAlign: TextAlign.center),
                  ]),
                ),
              ),
            ],
          ]),
        ),
        const SizedBox(height: Dim.section),
        _group([
          SwitchListTile(
            secondary: const IconBadge(Icons.trending_up),
            title: Text(s.t('earlyTitle')),
            subtitle: Text(s.t('earlySub')),
            value: store.earlyWarning,
            onChanged: (v) async {
              await store.setEarlyWarning(v);
              setState(() {});
            },
          ),
          Column(children: [
            SwitchListTile(
              secondary: const IconBadge(Icons.bedtime_outlined),
              title: Text(s.t('quietTitle')),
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
                child: Wrap(spacing: 20, children: [
                  hour(s.t('quietFrom'), store.quietFrom, (v) => store.setQuiet(v, store.quietTo)),
                  hour(s.t('quietTo'), store.quietTo, (v) => store.setQuiet(store.quietFrom, v)),
                ]),
              ),
          ]),
        ]),
        _group([
          ListTile(
            leading: const IconBadge(Icons.water_outlined),
            title: Text(s.t('addRiver')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SetupScreen())),
          ),
          _familyBlock(),
        ]),
        if (kShowDemo)
          _group([
            SwitchListTile(
              secondary: const IconBadge(Icons.science_outlined),
              title: Text(s.t('demo')),
              subtitle: Text(s.t('demoSub')),
              value: store.demoMode,
              onChanged: (v) async {
                await store.setDemoMode(v);
                setState(() {});
              },
            ),
            if (store.demoMode)
              Padding(
                padding: const EdgeInsets.all(16),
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
            leading: const IconBadge(Icons.help_outline),
            title: Text(s.t('howTo')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              currentTab.value = 0;
              tourRequest.value++;
            },
          ),
          ListTile(
            leading: const IconBadge(Icons.lock_outline),
            title: Text(s.t('privacyPolicy')),
            trailing: const Icon(Icons.open_in_new, size: 20),
            onTap: () => launchUrl(Uri.parse(kPrivacyUrl), mode: LaunchMode.externalApplication),
          ),
          ListTile(
            leading: const IconBadge(Icons.account_balance_outlined),
            title: Text(s.t('dataSource')),
            subtitle: const Text('Disaster Management Centre (dmc.gov.lk)'),
            trailing: const Icon(Icons.open_in_new, size: 20),
            onTap: () => launchUrl(Uri.parse(kDmcUrl), mode: LaunchMode.externalApplication),
          ),
        ]),
      ]),
    );
  }
}
