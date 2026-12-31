import 'dart:async';

import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../config.dart';
import '../l10n/place_names.dart';
import '../services/share_card.dart';
import '../models/station.dart';
import '../services/monitor.dart';
import '../theme.dart';
import '../widgets/app_nav_bar.dart';
import '../widgets/common.dart';
import 'critical.dart';
import 'detail.dart';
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
  final _helpKey = GlobalKey();
  final _shareKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    currentTab.addListener(_onTabChanged);
    tourRequest.addListener(_onTourRequest);
    app.addListener(_onAppChanged);
    _refresh();
    // While the app is open, check every 5 minutes (the background check runs every 15).
    _timer = Timer.periodic(const Duration(minutes: 5), (_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    currentTab.removeListener(_onTabChanged);
    tourRequest.removeListener(_onTourRequest);
    app.removeListener(_onAppChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Home stays alive under the other tabs, so it hears about changes here.
  void _onTabChanged() {
    if (currentTab.value == 0) _refresh();
  }

  void _onTourRequest() {
    if (mounted) _startTour();
  }

  void _onAppChanged() {
    if (mounted) setState(() {});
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
      choice('SMS', const Icon(Icons.sms, color: Colors.white, size: 36), const Color(0xFF0277BD), () {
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
          child: Padding(padding: Dim.pagePadding, child: _messageButtons(ctx, text)),
        ),
      );

  /// Call the DMC or an ambulance, or ask family for help.
  Future<void> _getHelp() {
    final s = app.s;
    final nums = app.store.familyNumbers;
    // One medium round icon with a short name, two to a row.
    Widget choice(IconData icon, String label, VoidCallback onTap) => Semantics(
          button: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(Dim.card),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                CircleAvatar(radius: 32, backgroundColor: Palette.blue, child: Icon(icon, size: 30, color: Palette.card)),
                const SizedBox(height: 8),
                Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, height: 1.3, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        );
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) {
        final choices = [
          choice(Icons.call, s.t('helpDmc'), () => launchUrl(Uri.parse('tel:117'))),
          choice(Icons.local_hospital_outlined, s.t('helpAmbulance'), () => launchUrl(Uri.parse('tel:1990'))),
          // Rings the number marked as first in Settings. The number itself stays hidden.
          if (nums.isNotEmpty)
            choice(Icons.family_restroom, s.t('callFamily'), () => launchUrl(Uri.parse('tel:${nums.first}'))),
          // Named for what it sends, so it isn't mistaken for "Tell family I am safe".
          choice(Icons.sms_outlined, s.t('textHelp'), () {
            Navigator.pop(ctx);
            _send('${s.t('helpText')}\n${s.t('safeSent')} $kAppLink');
          }),
        ];
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Text(s.t('getHelp'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              for (var i = 0; i < choices.length; i += 2)
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: choices[i]),
                  Expanded(child: i + 1 < choices.length ? choices[i + 1] : const SizedBox()),
                ]),
            ]),
          ),
        );
      },
    );
  }

  /// Start the tour once, but never over a flood or over another screen.
  void _maybeStartTour(List<StationState> states) {
    if (!_tourDue || states.isEmpty) return;
    if (states.any((e) => e.status.rank >= FloodStatus.minor.rank)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_tourDue || !(ModalRoute.of(context)?.isCurrent ?? false) || currentTab.value != 0) return;
      _tourDue = false;
      _startTour();
    });
  }

  Future<void> _startTour() async {
    final s = app.s;
    final steps = [
      TourStep(_bannerKey, s.t('t1t'), s.t('t1b')),
      TourStep(_cardKey, s.t('t2t'), s.t('t2b')),
      TourStep(_helpKey, s.t('t4t'), s.t('t4b')),
      TourStep(_shareKey, s.t('t5t'), s.t('t5b')),
      TourStep(navBarKey, s.t('t6t'), s.t('t6b')),
    ].where((step) => step.target.currentContext != null).toList();
    await showTour(context, steps);
    await app.store.setWalkthroughSeen();
  }

  /// Short advert added to every message people send, so it spreads.
  String _ad() => '${app.s.t('adLine')} $kAppLink';

  String _statusSummary(List<StationState> states) {
    final s = app.s;
    final lines = [
      for (final st in states)
        '${st.station.riverL} (${st.station.placeL}): ${s.status(st.status)}${st.level == null ? '' : ', ${fmtM(st.level!)}'}'
    ];
    return '${s.t('statusText')}\n${lines.join('\n')}';
  }

  @override
  Widget build(BuildContext context) {
    final s = app.s;
    final states = _bySeverity(_states);
    final worst = states == null || states.isEmpty
        ? FloodStatus.normal
        : states.map((e) => e.status).reduce((a, b) => a.rank >= b.rank ? a : b);
    final others = [...?states?.where((e) => e.status != FloodStatus.normal).skip(1)];

    return Scaffold(
      appBar: AppBar(
        // A little taller, to hold the "safe" line under the name.
        toolbarHeight: 64,
        title: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          PageTitle(s.t('appName')),
          if (states != null && states.isNotEmpty && worst == FloodStatus.normal)
            // The answer to "am I safe?" when nothing is wrong.
            FittedBox(
              key: _bannerKey,
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Row(children: [
                Icon(Icons.check_circle, size: 15, color: FloodStatus.normal.ink),
                const SizedBox(width: 4),
                Text(s.t('safeShort'),
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: FloodStatus.normal.ink)),
              ]),
            ),
        ]),
        actions: [
          if (app.store.demoMode)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Chip(label: Text(s.t('demo')), visualDensity: VisualDensity.compact),
            ),
          // Light / dark. Until it is tapped the app follows the phone's setting.
          IconButton(
            tooltip: Palette.dark ? s.t('themeLight') : s.t('themeDark'),
            icon: Icon(Palette.dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined, color: Palette.blue),
            onPressed: () => app.setThemeMode(Palette.dark ? 'light' : 'dark'),
          ),
          IconButton(
            tooltip: s.t('howTo'),
            icon: Icon(Icons.help_outline, color: Palette.blue),
            onPressed: _states == null ? null : _startTour,
          ),
        ],
      ),
      // Float in the corner so they stay in reach however far the list is scrolled: a bell
      // counting the other raised rivers, then "I am safe" and help once any river reaches
      // Minor flood.
      floatingActionButton: others.isEmpty && worst.rank < FloodStatus.minor.rank
          ? null
          : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
              if (others.isNotEmpty)
                _roundButton(Icons.notifications_active_outlined, s.t('otherShort'), Palette.tint, Palette.blue,
                    () => _showOthers(others), count: others.length),
              if (worst.rank >= FloodStatus.minor.rank) ...[
                const SizedBox(height: 10),
                Column(key: _helpKey, mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                  _roundButton(Icons.favorite_outline, s.t('safeLabel'), const Color(0xFFC8E6C9), const Color(0xFF1B5E20),
                      () => _send('${s.t('safeText')}\n${s.t('safeSent')} $kAppLink')),
                  const SizedBox(height: 10),
                  _roundButton(Icons.sos, s.t('needHelp'), const Color(0xFFFFCDD2), const Color(0xFF8E1B1B), _getHelp),
                ]),
              ],
            ]),
      body: RefreshIndicator(
        onRefresh: _refresh,
        // Not a lazy list: the tour needs every control to exist.
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          // Room at the end so the floating buttons never cover the last card.
          padding: others.isEmpty && worst.rank < FloodStatus.minor.rank
              ? Dim.pagePadding
              : Dim.pagePadding.copyWith(bottom: 310),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (_error != null) _banner(Icons.cloud_off, _error!, FloodStatus.major.chip, FloodStatus.major.onChip),
          if (_error != null && states != null) const SizedBox(height: 12),
          if (states == null && _error == null)
            const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator())),
          if (states != null) ...[
            if (_newest(states) case final at? when DateTime.now().difference(at).inHours >= 6) ...[
              _banner(Icons.schedule, s.f('staleWarn', {'t': _fmtTime(at)}), FloodStatus.alert.chip, FloodStatus.alert.ink),
              const SizedBox(height: 12),
            ],
            // When every river is normal the line under the app's name says so; the panel is
            // only for a river that needs attention.
            if (worst != FloodStatus.normal) ...[
              KeyedSubtree(key: _bannerKey, child: _hero(states, worst)),
              const SizedBox(height: Dim.gap),
            ],
            for (var i = 0; i < states.length; i++)
              i == 0 ? KeyedSubtree(key: _cardKey, child: _card(states[i])) : _card(states[i]),
            const SizedBox(height: 4),
            OutlinedButton.icon(
              key: _shareKey,
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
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

  /// Most serious river first; rivers at the same stage keep their usual order.
  static List<StationState>? _bySeverity(List<StationState>? states) {
    if (states == null) return null;
    return [
      for (final stage in FloodStatus.values.reversed) ...states.where((e) => e.status == stage),
    ];
  }

  /// A floating round button with its name on a small label underneath.
  Widget _roundButton(IconData icon, String label, Color fill, Color ink, VoidCallback onTap, {int? count}) => Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            width: 104,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              FloatingActionButton(
                heroTag: label,
                backgroundColor: fill,
                foregroundColor: ink,
                shape: const CircleBorder(),
                onPressed: onTap,
                child: count == null
                    ? Icon(icon, size: 28)
                    : Badge(
                        label: Text('$count'),
                        backgroundColor: Palette.sos,
                        textColor: Colors.white,
                        child: Icon(icon, size: 28),
                      ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Palette.card,
                  border: Border.all(color: Palette.line),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(label,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, height: 1.25, fontWeight: FontWeight.w700, color: Palette.text)),
              ),
            ]),
          ),
        ),
      );

  /// The other raised rivers, in a list opened from the bell.
  Future<void> _showOthers(List<StationState> others) {
    final s = app.s;
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Text(s.t('otherTitle'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            for (final st in others)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(st.station.riverL, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(st.station.placeL),
                trailing: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 160), child: StatusChip(st.status)),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => DetailScreen(state: st)));
                },
              ),
          ]),
        ),
      ),
    );
  }

  /// The warning at the top while a river is above normal.
  Widget _hero(List<StationState> states, FloodStatus worst) {
    final s = app.s;
    final raised = states.where((e) => e.status != FloodStatus.normal).toList(); // most serious first
    final first = raised.first;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: worst.chip,
        borderRadius: BorderRadius.circular(Dim.card),
        border: Border.all(color: worst.strong, width: 2),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CircleAvatar(
          radius: 24,
          backgroundColor: worst.onChip,
          child: Icon(Icons.warning_amber_rounded, size: 28, color: worst.chip),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // How bad, then where. The cards below give the details, most serious river first.
            Text(s.status(first.status),
                style: TextStyle(color: worst.onChip, fontSize: 24, height: 1.25, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('${first.station.riverL} · ${first.station.placeL}',
                style: TextStyle(color: worst.onChip, fontSize: 16, height: 1.35, fontWeight: FontWeight.w600)),
          ]),
        ),
      ]),
    );
  }

  Widget _banner(IconData icon, String text, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Icon(icon, color: fg, size: 20),
          const SizedBox(width: 12),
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
      padding: const EdgeInsets.only(bottom: Dim.gap),
      child: AppCard(
        border: status == FloodStatus.normal ? null : status.strong,
        borderWidth: status == FloodStatus.normal ? 1 : 2,
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DetailScreen(state: st))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(station.riverL, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                Text(station.placeL, style: TextStyle(fontSize: 14, color: Palette.muted)),
              ]),
            ),
            if (level != null) ...[
              const SizedBox(width: 8),
              ConstrainedBox(constraints: const BoxConstraints(maxWidth: 150), child: StatusChip(status)),
            ],
          ]),
          const SizedBox(height: 12),
          if (level != null) ...[
            Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, runSpacing: 2, children: [
              LevelText(level),
              TrendLabel(st.ratePerHour),
            ]),
            const SizedBox(height: 12),
            LevelBar(station: station, level: level),
            const SizedBox(height: 12),
          ],
          Text(detail,
              style: TextStyle(
                  fontSize: 15,
                  height: 1.45,
                  color: Palette.text,
                  fontWeight: status == FloodStatus.normal ? FontWeight.w400 : FontWeight.w600)),
          const SizedBox(height: 8),
          Row(children: [
            Icon(Icons.schedule, size: 15, color: Palette.muted),
            const SizedBox(width: 4),
            Expanded(
              child: Text(st.latest == null ? '' : '${s.t('updated')} ${ago(st.latest!.time)}',
                  style: TextStyle(fontSize: 13, color: Palette.muted)),
            ),
            Icon(Icons.chevron_right, size: 20, color: Palette.muted),
          ]),
          if (danger) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Palette.sos, foregroundColor: Colors.white),
                onPressed: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => CriticalScreen(deviceKey: station.deviceKey))),
                child: Text(s.t('whatToDo')),
              ),
            ),
          ],
        ]),
      ),
    );
  }
}
