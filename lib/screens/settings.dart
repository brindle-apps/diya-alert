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

/// The pages behind the Settings menu.
enum SettingsSection { alerts, family, extra, help }

/// With no [section] this is the Settings tab: a short menu that fits on one screen.
/// With a [section] it is that page, opened from the menu.
class SettingsScreen extends StatefulWidget {
  final SettingsSection? section;

  /// Empty hides the Buy me a coffee button.
  final String coffeeUrl;
  const SettingsScreen({super.key, this.section, this.coffeeUrl = kCoffeeUrl});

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
    await _askWhoFirst();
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

  /// With more than one family number, ask which one to ring in an emergency.
  Future<void> _askWhoFirst() async {
    final nums = app.store.familyNumbers;
    if (nums.length < 2 || !mounted) return;
    final n = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(app.s.t('whoFirst')),
        children: [
          for (final n in nums)
            SimpleDialogOption(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              onPressed: () => Navigator.pop(ctx, n),
              child: Text(n, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            ),
        ],
      ),
    );
    if (n == null) return;
    await app.store.setFirstFamilyNumber(n);
    if (mounted) setState(() {});
  }

  Widget _familyBlock() {
    final s = app.s;
    final nums = app.store.familyNumbers;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.t('familyHelp'), style: TextStyle(fontSize: 14, height: 1.4, color: Palette.muted)),
        if (nums.length > 1) ...[
          const SizedBox(height: 4),
          Text(s.t('firstHelp'), style: TextStyle(fontSize: 14, height: 1.4, color: Palette.muted)),
        ],
        const SizedBox(height: 12),
        for (final n in nums)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: DecoratedBox(
              decoration: BoxDecoration(color: Palette.tint, borderRadius: BorderRadius.circular(Dim.button)),
              child: Row(children: [
                if (nums.length > 1)
                  IconButton(
                    tooltip: s.t('callFirst'),
                    isSelected: n == nums.first,
                    icon: Icon(Icons.star_border, size: 22, color: Palette.blue),
                    selectedIcon: Icon(Icons.star, size: 22, color: Palette.blue),
                    onPressed: () async {
                      await app.store.setFirstFamilyNumber(n);
                      if (mounted) setState(() {});
                    },
                  )
                else ...[
                  const SizedBox(width: 16),
                  Icon(Icons.person_outline, size: 20, color: Palette.blue),
                  const SizedBox(width: 12),
                ],
                Expanded(child: Text(n, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
                IconButton(
                  tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
                  icon: Icon(Icons.close, size: 20, color: Palette.muted),
                  onPressed: () async {
                    await app.store.setFamilyNumbers([...nums]..remove(n));
                    if (mounted) setState(() {});
                  },
                ),
              ]),
            ),
          ),
        OutlinedButton.icon(
            onPressed: _fromContacts, icon: const Icon(Icons.contacts_outlined), label: Text(s.t('familyContacts'))),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: _typeNumber, icon: const Icon(Icons.add), label: Text(s.t('familyType'))),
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

  /// A row with a switch. The explanation runs under the switch too, so it is not squeezed into
  /// a narrow column. A null [value] means it cannot be switched off.
  Widget _switchRow({
    required Widget badge,
    required String title,
    required String sub,
    required bool? value,
    ValueChanged<bool>? onChanged,
    String? note,
  }) =>
      MergeSemantics(
        child: InkWell(
          onTap: value == null || onChanged == null ? null : () => onChanged(!value),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                badge,
                const SizedBox(width: 12),
                Expanded(child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
                if (value != null) Switch(value: value, onChanged: onChanged),
              ]),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 52),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(sub, style: TextStyle(fontSize: 14, height: 1.4, color: Palette.muted)),
                  if (note != null) ...[
                    const SizedBox(height: 4),
                    Text(note, style: TextStyle(fontSize: 14, color: Palette.blue, fontWeight: FontWeight.w700)),
                  ],
                ]),
              ),
            ]),
          ),
        ),
      );

  Widget _stage(FloodStatus st, String sub, bool? value, ValueChanged<bool>? onChanged) => _switchRow(
        badge: IconBadge(
            switch (st) {
              FloodStatus.alert => Icons.notifications_none,
              FloodStatus.minor => Icons.notifications_active_outlined,
              _ => Icons.campaign_outlined,
            },
            color: st.onChip,
            background: st.chip),
        title: app.s.status(st),
        sub: sub,
        value: value,
        onChanged: onChanged,
        note: value == null ? app.s.t('alwaysOn') : null,
      );

  /// Plays each kind of alert, so people can hear that their phone rings.
  Widget _testBlock() {
    final s = app.s;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.t('sendTest'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        const SizedBox(height: 12),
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
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  ),
                  onPressed: () => _test(st),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.volume_up_outlined, size: 20),
                    const SizedBox(height: 4),
                    NarrowLabel(s.status(st), center: true, style: const TextStyle(fontSize: 13)),
                  ]),
                ),
              ),
            ],
          ]),
        ),
      ]),
    );
  }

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
    Widget hour(String label, int value, Future<void> Function(int) save) => InputDecorator(
          decoration: InputDecoration(labelText: label, contentPadding: const EdgeInsets.symmetric(horizontal: 12)),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              isExpanded: true,
              value: value,
              items: [
                for (var h = 0; h < 24; h++)
                  DropdownMenuItem(value: h, child: Text('${h.toString().padLeft(2, '0')}:00'))
              ],
              onChanged: (v) async {
                await save(v!);
                setState(() {});
              },
            ),
          ),
        );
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

    void open(Widget page) async {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
      if (mounted) setState(() {});
    }

    Widget item(IconData icon, String title, String sub, Widget page) => ListTile(
          minVerticalPadding: 14,
          leading: IconBadge(icon),
          title: Text(title),
          subtitle: Text(sub, maxLines: 3, overflow: TextOverflow.ellipsis),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => open(page),
        );

    List<Widget> menu() {
      final on = [
        if (store.notifyAlert) s.status(FloodStatus.alert),
        if (store.notifyMinor) s.status(FloodStatus.minor),
        s.status(FloodStatus.major),
      ];
      return [
        SectionTitle(s.t('language')),
        SizedBox(width: double.infinity, child: languages),
        const SizedBox(height: Dim.section),
        _group([
          item(Icons.notifications_active_outlined, s.t('riverAlerts'), on.join(', '),
              const SettingsScreen(section: SettingsSection.alerts)),
          item(Icons.water_outlined, s.t('myRivers'), s.f('watchingN', {'n': '${store.watched.length}'}),
              const SetupScreen()),
          item(Icons.family_restroom, s.t('familyLabel'), s.t('familyHelp'),
              const SettingsScreen(section: SettingsSection.family)),
          item(Icons.bedtime_outlined, s.t('extraAlerts'), '${s.t('earlyTitle')}, ${s.t('quietTitle')}',
              const SettingsScreen(section: SettingsSection.extra)),
          item(Icons.help_outline, s.t('helpAbout'), '${s.t('howTo')}, ${s.t('privacyPolicy')}',
              const SettingsScreen(section: SettingsSection.help)),
        ]),
      ];
    }

    final section = widget.section;
    final title = switch (section) {
      null => s.t('settings'),
      SettingsSection.alerts => s.t('riverAlerts'),
      SettingsSection.family => s.t('familyLabel'),
      SettingsSection.extra => s.t('extraAlerts'),
      SettingsSection.help => s.t('helpAbout'),
    };
    return Scaffold(
      // A page's name can be long in Sinhala and Tamil, so it wraps rather than shrinking.
      appBar: section == null
          ? AppBar(title: PageTitle(title))
          : AppBar(
              toolbarHeight: 72,
              titleSpacing: 4,
              title: Text(title, maxLines: 2, style: const TextStyle(fontSize: 18, height: 1.3, fontWeight: FontWeight.w800)),
            ),
      body: ListView(padding: Dim.pagePadding, children: switch (section) {
        null => menu(),
        SettingsSection.alerts => [
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Text(s.t('settingsIntro'), style: TextStyle(fontSize: 15, height: 1.5, color: Palette.muted)),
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
          _testBlock(),
        ]),
          ],
        SettingsSection.family => [_group([_familyBlock()])],
        SettingsSection.extra => [
        _group([
          _switchRow(
            badge: const IconBadge(Icons.trending_up),
            title: s.t('earlyTitle'),
            sub: s.t('earlySub'),
            value: store.earlyWarning,
            onChanged: (v) async {
              await store.setEarlyWarning(v);
              setState(() {});
            },
          ),
          Column(children: [
            _switchRow(
              badge: const IconBadge(Icons.bedtime_outlined),
              title: s.t('quietTitle'),
              sub: s.t('quietSub'),
              value: store.quietOn,
              onChanged: (v) async {
                await store.setQuietOn(v);
                setState(() {});
              },
            ),
            if (store.quietOn)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Row(children: [
                  Expanded(child: hour(s.t('quietFrom'), store.quietFrom, (v) => store.setQuiet(v, store.quietTo))),
                  const SizedBox(width: 12),
                  Expanded(child: hour(s.t('quietTo'), store.quietTo, (v) => store.setQuiet(store.quietFrom, v))),
                ]),
              ),
          ]),
        ]),
          ],
        SettingsSection.help => [
          // Where the readings come from, and that this isn't the DMC's own app.
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Text(s.t('warningsSource'), style: TextStyle(fontSize: 14, height: 1.5, color: Palette.muted)),
          ),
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
              Navigator.of(context).popUntil((r) => r.isFirst);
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
        if (widget.coffeeUrl.isNotEmpty)
          _group([
            ListTile(
              leading: const IconBadge(Icons.local_cafe_outlined),
              title: Text(s.t('coffee')),
              subtitle: Text(s.t('coffeeSub')),
              trailing: const Icon(Icons.open_in_new, size: 20),
              onTap: () => launchUrl(Uri.parse(widget.coffeeUrl), mode: LaunchMode.externalApplication),
            ),
          ]),
          ],
      }),
    );
  }
}
