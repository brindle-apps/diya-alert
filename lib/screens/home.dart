import 'dart:async';

import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../config.dart';
import '../services/share_card.dart';
import '../models/station.dart';
import '../services/monitor.dart';
import '../widgets/common.dart';
import 'critical.dart';
import 'detail.dart';
import 'safety.dart';
import 'warnings.dart';
import 'settings.dart';
import 'setup.dart';
import 'walkthrough.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  List<StationState>? _states;
  String? _error;
  Timer? _timer;
  bool _tourDue = !app.store.walkthroughSeen;

  // Things the guided tour points at.
  final _bannerKey = GlobalKey();
  final _cardKey = GlobalKey();
  final _editKey = GlobalKey();
  final _helpKey = GlobalKey();
  final _shareKey = GlobalKey();
  final _navKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
    // While the app is open, check every 5 minutes (the background check runs every 15).
    _timer = Timer.periodic(const Duration(minutes: 5), (_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    try {
      // Monitor.run fetches the readings and also sends any notifications due.
      final states = await Monitor.run(app.store);
      if (mounted) setState(() {
        _states = states;
        _error = null;
      });
      _maybeStartTour(states);
    } catch (e) {
      if (mounted) setState(() => _error = '$e'.replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _changeRivers() async {
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const SetupScreen()));
    if (changed == true) {
      setState(() => _states = null);
      _refresh();
    }
  }

  /// WhatsApp and SMS buttons for a prepared message. The person still presses send.
  Widget _messageButtons(BuildContext sheet, String text) {
    final nums = app.store.familyNumbers;
    Widget choice(String label, Widget glyph, Color bg, VoidCallback onTap) => Semantics(
          button: true,
          label: label,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            InkResponse(
              onTap: onTap,
              radius: 48,
              child: Container(
                width: 72,
                height: 72,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
                child: glyph,
              ),
            ),
            const SizedBox(height: 8),
            ExcludeSemantics(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))),
          ]),
        );
    return Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
      choice('WhatsApp', const FaIcon(FontAwesomeIcons.whatsapp, color: Colors.white, size: 40),
          const Color(0xFF25D366), () {
        Navigator.pop(sheet);
        launchUrl(Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}'), mode: LaunchMode.externalApplication);
      }),
      choice('SMS', const Icon(Icons.sms, color: Colors.white, size: 36), const Color(0xFF1D5FD1), () {
        Navigator.pop(sheet);
        final plain = text.replaceAll('*', '');
        launchUrl(Uri.parse('sms:${nums.join(',')}?body=${Uri.encodeComponent(plain)}'));
      }),
    ]);
  }

  /// "I am safe" message: choose WhatsApp or SMS.
  Future<void> _send(String text) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), child: _messageButtons(ctx, text)),
        ),
      );

  /// Call the DMC or an ambulance, or ask family for help.
  Future<void> _getHelp() {
    final s = app.s;
    Widget call(String label, String number) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
              backgroundColor: const Color(0xFFB3261E),
              foregroundColor: Colors.white,
            ),
            onPressed: () => launchUrl(Uri.parse('tel:$number')),
            icon: const Icon(Icons.call),
            label: Text(label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          ),
        );
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Text(s.t('getHelp'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            call(s.t('call117'), '117'),
            call(s.t('call1990'), '1990'),
            const SizedBox(height: 6),
            Text(s.t('msgFamily'), style: const TextStyle(color: Palette.muted)),
            const SizedBox(height: 12),
            _messageButtons(ctx, '${s.t('helpText')}\n${s.t('safeSent')} $kAppLink'),
          ]),
        ),
      ),
    );
  }

  /// Start the tour once, but never over a flood or over another screen.
  void _maybeStartTour(List<StationState> states) {
    if (!_tourDue || states.isEmpty) return;
    if (states.any((e) => e.status.rank >= FloodStatus.minor.rank)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_tourDue || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
      _tourDue = false;
      _startTour();
    });
  }

  Future<void> _startTour() async {
    final s = app.s;
    final steps = [
      TourStep(_bannerKey, s.t('t1t'), s.t('t1b')),
      TourStep(_cardKey, s.t('t2t'), s.t('t2b')),
      TourStep(_editKey, s.t('t3t'), s.t('t3b')),
      TourStep(_helpKey, s.t('t4t'), s.t('t4b')),
      TourStep(_shareKey, s.t('t5t'), s.t('t5b')),
      TourStep(_navKey, s.t('t6t'), s.t('t6b')),
    ].where((step) => step.target.currentContext != null).toList();
    await showTour(context, steps);
    await app.store.setWalkthroughSeen();
  }

  Future<void> _openSettings() async {
    final next = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => const SettingsScreen()));
    if (!mounted) return;
    if (next == 'tour') _startTour();
    _refresh();
  }

  Widget _bottomBar() {
    final s = app.s;
    return NavigationBar(
      key: _navKey,
      backgroundColor: Colors.white,
      selectedIndex: 0,
      onDestinationSelected: (i) {
        if (i == 1) Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WarningsScreen()));
        if (i == 2) Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SafetyScreen()));
        if (i == 3) _openSettings();
      },
      destinations: [
        NavigationDestination(icon: const Icon(Icons.home_outlined), label: s.t('navHome')),
        NavigationDestination(icon: const Icon(Icons.campaign_outlined), label: s.t('navWarnings')),
        NavigationDestination(icon: const Icon(Icons.health_and_safety_outlined), label: s.t('navSafety')),
        NavigationDestination(icon: const Icon(Icons.settings_outlined), label: s.t('navSettings')),
      ],
    );
  }

  /// Short advert added to every message people send, so it spreads.
  String _ad() => '${app.s.t('adLine')} $kAppLink';

  String _statusSummary(List<StationState> states) {
    final s = app.s;
    final lines = [
      for (final st in states)
        '${st.station.river} (${st.station.place}): ${s.status(st.status)}${st.level == null ? '' : ', ${fmtM(st.level!)}'}'
    ];
    return '${s.t('statusText')}\n${lines.join('\n')}';
  }

  @override
  Widget build(BuildContext context) {
    final s = app.s;
    final states = _states;
    final worst = states == null || states.isEmpty
        ? FloodStatus.normal
        : states.map((e) => e.status).reduce((a, b) => a.rank >= b.rank ? a : b);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('appName'), style: const TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          if (app.store.demoMode)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Chip(label: Text(s.t('demo')), visualDensity: VisualDensity.compact),
            ),
          IconButton(
            tooltip: s.t('howTo'),
            icon: const Icon(Icons.help_outline, color: Palette.blue),
            onPressed: _states == null ? null : _startTour,
          ),
        ],
      ),
      bottomNavigationBar: _bottomBar(),
      body: RefreshIndicator(
        onRefresh: _refresh,
        // Not a lazy list: the tour needs every control to exist.
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (_error != null) _banner(Icons.cloud_off, _error!, const Color(0xFFFDE2E2), const Color(0xFFA31818)),
          if (states == null && _error == null)
            const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator())),
          if (states != null) ...[
            if (_newest(states) case final at? when DateTime.now().difference(at).inHours >= 6) ...[
              _banner(Icons.schedule, s.f('staleWarn', {'t': _fmtTime(at)}), const Color(0xFFFFF1C7), const Color(0xFF6B4A00)),
              const SizedBox(height: 10),
            ],
            KeyedSubtree(
              key: _bannerKey,
              child: worst == FloodStatus.normal
                  ? _banner(Icons.check, s.t('allSafe'), FloodStatus.normal.chip, FloodStatus.normal.ink)
                  : _banner(Icons.warning_amber_rounded, _alertLines(states), worst.chip, worst.ink),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 0, 10),
              child: Row(children: [
                Expanded(
                  child: Text(s.f('watchingN', {'n': '${states.length}'}),
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Palette.muted)),
                ),
                OutlinedButton(key: _editKey, onPressed: _changeRivers, child: Text(s.t('edit'))),
              ]),
            ),
            for (var i = 0; i < states.length; i++)
              i == 0 ? KeyedSubtree(key: _cardKey, child: _card(states[i])) : _card(states[i]),
            const SizedBox(height: 4),
            // Help and "I am safe" appear once any watched river reaches Minor flood.
            if (worst.rank >= FloodStatus.minor.rank) ...[
              Column(key: _helpKey, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(60),
                    backgroundColor: const Color(0xFFB3261E),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: _getHelp,
                  icon: const Icon(Icons.sos),
                  label: Text(s.t('needHelp'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    backgroundColor: const Color(0xFF1E6B45),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () => _send('${s.t('safeText')}\n${s.t('safeSent')} $kAppLink'),
                  icon: const Icon(Icons.favorite_outline),
                  label: Text(s.t('tellFamily')),
                ),
              ]),
              const SizedBox(height: 10),
            ],
            OutlinedButton.icon(
              key: _shareKey,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              // Shares the river status picture and text straight away.
              onPressed: () => ShareCard.share(states, s, '${_statusSummary(states)}\n\n${_ad()}'),
              icon: const Icon(Icons.share_outlined),
              label: Text(s.t('shareStatus')),
            ),
          ],
          ]),
        ),
      ),
    );
  }

  /// Hours since the newest reading, or null in demo mode / when there are none.
  /// e.g. "Mon 7 Dec, 6:30 PM", in Sri Lanka time.
  String _fmtTime(DateTime t) {
    final l = t.toUtc().add(const Duration(hours: 5, minutes: 30));
    const d = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final h12 = l.hour % 12 == 0 ? 12 : l.hour % 12;
    return '${d[l.weekday - 1]} ${l.day} ${m[l.month - 1]}, $h12:${l.minute.toString().padLeft(2, '0')} ${l.hour < 12 ? 'AM' : 'PM'}';
  }

  DateTime? _newest(List<StationState> states) {
    if (app.store.demoMode) return null;
    DateTime? newest;
    for (final st in states) {
      final l = st.latest?.time;
      if (l != null && (newest == null || l.isAfter(newest))) newest = l;
    }
    return newest;
  }

  /// One line for each river at Alert level or higher, most serious first.
  String _alertLines(List<StationState> states) {
    final s = app.s;
    final raised = states.where((e) => e.status != FloodStatus.normal).toList()
      ..sort((a, b) => b.status.rank.compareTo(a.status.rank));
    return raised
        .map((e) => s.f('riverAtLevel',
            {'river': e.station.river, 'place': e.station.place, 'status': s.status(e.status)}))
        .join('\n');
  }

  Widget _banner(IconData icon, String text, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Icon(icon, color: fg, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: TextStyle(color: fg, fontWeight: FontWeight.w600, fontSize: 14))),
        ]),
      );

  Widget _card(StationState st) {
    final s = app.s;
    final station = st.station;
    final level = st.level;
    final status = st.status;
    final danger = status.rank >= FloodStatus.major.rank;
    String detail;
    if (level == null) {
      detail = st.error ?? s.t('noData');
    } else if (status == FloodStatus.normal) {
      final alert = station.levelFor(FloodStatus.alert);
      detail = alert == null
          ? s.action(status)
          : s.f('belowAlertFmt', {'n': (alert.value - level).toStringAsFixed(2)});
    } else {
      final hrs = st.hoursToNext();
      final next = station.nextAbove(level);
      detail = s.action(status) +
          (hrs != null && next != null && hrs < 48
              ? ' ${s.f('reachIn', {'s': s.status(next.status), 'v': '${next.value}', 'h': '${hrs.ceil()}'})}'
              : '');
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
              color: status == FloodStatus.normal ? Palette.line : status.strong,
              width: status == FloodStatus.normal ? 1 : 2),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DetailScreen(state: st))),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(station.river, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    Text(
                        st.latest == null ? station.place : '${station.place} · ${s.t('updated')} ${ago(st.latest!.time)}',
                        style: const TextStyle(fontSize: 13, color: Palette.muted)),
                  ]),
                ),
                if (level != null) StatusChip(status),
              ]),
              const SizedBox(height: 12),
              if (level != null) ...[
                Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 10, children: [
                  Text(fmtM(level), style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w700)),
                  TrendLabel(st.ratePerHour),
                ]),
                const SizedBox(height: 12),
                LevelBar(station: station, level: level),
                const SizedBox(height: 12),
              ],
              Text(detail, style: const TextStyle(fontSize: 14, height: 1.45, color: Palette.text)),
              if (danger) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: status.strong),
                    onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => CriticalScreen(deviceKey: station.deviceKey))),
                    child: Text(s.t('whatToDo'), style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
