import 'package:flutter/material.dart';

import '../app_state.dart';
import '../l10n/place_names.dart';
import '../models/station.dart';
import '../services/location.dart';
import '../services/monitor.dart';
import '../services/nearby.dart';
import '../services/notifications.dart';
import '../services/search.dart';

class SetupScreen extends StatefulWidget {
  final bool firstRun;
  const SetupScreen({super.key, this.firstRun = false});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> with WidgetsBindingObserver {
  List<Station>? _all;
  String? _error;
  String? _region;
  String _query = '';
  final Set<String> _picked = {...app.store.watched};
  bool _saving = false;

  // "Find gauges near me": the position is used once and never kept.
  List<NearbyGauge>? _nearby;
  String? _nearMsg; // string key explaining why there is no list
  bool _nearNeedsSettings = false;
  bool _locating = false;
  bool _retryOnResume = false; // true while the person is in the phone's settings

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Coming back from the phone's location or app settings: look again, so the
  /// screen updates by itself and the person does not have to tap the button.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _retryOnResume) {
      _retryOnResume = false;
      if (mounted && !_locating) _findNearby();
    }
  }

  Future<void> _findNearby() async {
    final all = _all;
    if (all == null) return;
    setState(() {
      _locating = true;
      _nearMsg = null;
      _nearNeedsSettings = false;
    });
    final r = await findMe();
    if (!mounted) return;
    // Location switched off, or blocked for this app: ask in a pop-up that
    // goes straight to the right phone setting, rather than a line of text.
    if (r.outcome == LocationOutcome.serviceOff || r.outcome == LocationOutcome.deniedForever) {
      setState(() => _locating = false);
      await _askLocationSetting(r.outcome == LocationOutcome.serviceOff);
      return;
    }
    setState(() {
      _locating = false;
      switch (r.outcome) {
        case LocationOutcome.ok:
          _nearby = nearestGauges(r.lat!, r.lon!, all);
          _nearMsg = _nearby!.isEmpty ? 'noneNear' : null;
        case LocationOutcome.serviceOff:
          _nearby = null;
          _nearMsg = 'locOff';
        case LocationOutcome.denied:
          _nearby = null;
          _nearMsg = 'locDenied';
        case LocationOutcome.deniedForever:
          _nearby = null;
          _nearMsg = 'locDeniedForever';
          _nearNeedsSettings = true;
        case LocationOutcome.failed:
          _nearby = null;
          _nearMsg = 'locFailed';
      }
    });
  }

  Future<void> _askLocationSetting(bool serviceOff) async {
    final s = app.s;
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.location_off_outlined),
        title: Text(s.t(serviceOff ? 'locOffTitle' : 'locBlockedTitle')),
        content: Text(s.t(serviceOff ? 'locOffBody' : 'locBlockedBody')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.t('notNow'))),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.t(serviceOff ? 'turnOn' : 'openSettings')),
          ),
        ],
      ),
    );
    if (go == true) {
      _retryOnResume = true;
      await (serviceOff ? openLocationSettings() : openPhoneSettings());
    }
  }

  /// Results of "Find gauges near me", shown at the top of the scrolling list.
  List<Widget> _nearSection() {
    final s = app.s;
    final list = _nearby;
    return [
      if (_nearMsg != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.t(_nearMsg!), style: const TextStyle(fontSize: 14, height: 1.4, color: Palette.text)),
            if (_nearNeedsSettings)
              TextButton(onPressed: openPhoneSettings, child: Text(s.t('openSettings'))),
          ]),
        ),
      if (list != null && list.isNotEmpty) ...[
        Text(s.t('nearYou'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(s.t('nearHint'), style: const TextStyle(fontSize: 13, height: 1.4, color: Palette.muted)),
        const SizedBox(height: 10),
        for (final n in list) _tile(n.station, km: n.km),
        const Divider(height: 28),
      ],
    ];
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final list = await app.repo.stations();
      setState(() {
        _all = list;
        _region ??= _regions(list).first;
      });
    } catch (e) {
      setState(() => _error = '$e'.replaceFirst('Exception: ', ''));
    }
  }

  /// True when the ticks differ from what is saved.
  bool get _changed {
    final saved = app.store.watched.toSet();
    return saved.length != _picked.length || !saved.containsAll(_picked);
  }

  Future<void> _confirmDiscard() async {
    final s = app.s;
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.t('discardQ')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.t('keepEditing'))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.t('discard'))),
        ],
      ),
    );
    if (discard == true && mounted) Navigator.of(context).pop();
  }

  List<String> _regions(List<Station> list) => (list.map((s) => s.region).toSet().toList()..sort());

  Future<void> _save() async {
    setState(() => _saving = true);
    await app.store.setWatched(_picked.toList());
    await Notifier.requestPermissions();
    await Monitor.schedule();
    try {
      await Monitor.run(app.store); // first check straight away
    } catch (_) {}
    if (!mounted) return;
    if (widget.firstRun) {
      app.changed();
    } else {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = app.s;
    final all = _all;
    return PopScope(
      canPop: widget.firstRun || !_changed,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _confirmDiscard();
      },
      child: Scaffold(
      appBar: widget.firstRun ? null : AppBar(title: Text(s.t('addRiver'))),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (widget.firstRun) ...[
              Text(s.t('whereLive'), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(s.t('whereLiveSub'), style: const TextStyle(fontSize: 15, height: 1.5, color: Palette.muted)),
              const SizedBox(height: 18),
            ],
            if (_error != null)
              Expanded(
                child: Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton(onPressed: _load, child: Text(s.t('tryAgain'))),
                  ]),
                ),
              )
            else if (all == null)
              const Expanded(child: Center(child: CircularProgressIndicator()))
            else ...[
              OutlinedButton.icon(
                onPressed: _locating ? null : _findNearby,
                icon: _locating
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.my_location),
                label: Text(s.t('nearMe')),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 4),
              Text(s.t('nearMeNote'), style: const TextStyle(fontSize: 12, color: Palette.muted)),
              const SizedBox(height: 10),
              TextField(
                decoration: InputDecoration(
                  hintText: s.t('searchHint'),
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
              ),
              const SizedBox(height: 10),
              if (_query.isEmpty)
                DropdownButtonFormField<String>(
                  value: _region,
                  decoration: InputDecoration(
                    labelText: s.t('riverLabel'),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  items: [
                    for (final r in _regions(all)) DropdownMenuItem(value: r, child: Text(localRiver(prettyName(r), app.s.lang))),
                  ],
                  onChanged: (v) => setState(() => _region = v),
                ),
              if (_picked.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(s.t('watchingNow'), style: const TextStyle(fontSize: 13, color: Palette.muted)),
                const SizedBox(height: 6),
                Wrap(spacing: 8, runSpacing: 4, children: [
                  for (final st in all.where((x) => _picked.contains(x.deviceKey)))
                    InputChip(
                      label: Text('${st.riverL} · ${st.placeL}'),
                      onDeleted: () => setState(() => _picked.remove(st.deviceKey)),
                    ),
                ]),
              ],
              const SizedBox(height: 14),
              Text(_query.isEmpty ? s.t('riversHere') : s.t('matches'),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(s.t('tickToWatch'), style: const TextStyle(fontSize: 13, color: Palette.muted)),
              const SizedBox(height: 10),
              Expanded(
                child: ListView(children: [
                  if (_query.isEmpty) ..._nearSection(),
                  for (final st in all.where((x) => _query.isEmpty
                      ? x.region == _region
                      : gaugeMatches(x.river, x.place, _query)))
                    _tile(st),
                ]),
              ),
              const SizedBox(height: 12),
              if (_picked.isEmpty) ...[
                Text(s.t('pickOne'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFFA31818))),
                const SizedBox(height: 8),
              ],
              SizedBox(
                height: 56,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: Palette.navy,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: _picked.isEmpty || _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text('${s.t(widget.firstRun ? 'startWatching' : 'saveChanges')} (${_picked.length})',
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ]),
        ),
      ),
      ),
    );
  }

  Widget _tile(Station st, {double? km}) {
    final on = _picked.contains(st.deviceKey);
    final sub = app.s.f('gauge', {'p': st.placeL});
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: on ? Palette.blue : Palette.line, width: on ? 2 : 1),
        ),
        child: CheckboxListTile(
          value: on,
          controlAffinity: ListTileControlAffinity.leading,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text(st.riverL, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(km == null ? sub : app.s.f('awayFmt', {'g': sub, 'd': formatDistance(km)})),
          onChanged: (v) => setState(() => v == true ? _picked.add(st.deviceKey) : _picked.remove(st.deviceKey)),
        ),
      ),
    );
  }
}
