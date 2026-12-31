import 'dart:async';

import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../config.dart';
import '../data/warnings.dart';
import '../l10n/place_names.dart';
import '../services/share_card.dart';
import '../models/station.dart';
import '../services/app_update.dart';
import '../services/monitor.dart';
import '../services/notifications.dart';
import '../theme.dart';
import '../widgets/app_nav_bar.dart';
import '../widgets/common.dart';
import '../widgets/update_button.dart';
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
  OfficialWarning? _latest;
  Timer? _timer;
  bool _notifOff = false;
  bool _tourDue = !app.store.walkthroughSeen;
  final _update = AppUpdate();

  // Things the guided tour points at.
  final _bannerKey = GlobalKey();
  final _levelsKey = GlobalKey();
  final _helpKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    currentTab.addListener(_onTabChanged);
    tourRequest.addListener(_onTourRequest);
    app.addListener(_onAppChanged);
    _refresh();
    _update.check();
    // While the app is open, check every 5 minutes (the background check runs every 15).
    _timer = Timer.periodic(const Duration(minutes: 5), (_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _update.dispose();
    currentTab.removeListener(_onTabChanged);
    tourRequest.removeListener(_onTourRequest);
    app.removeListener(_onAppChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Home stays alive under the other tabs, so it hears about changes here.
  void _onTabChanged() {
    // Tabs 0 and 1 are both this screen: Home and River levels.
    if (currentTab.value > 1) return;
    setState(() {});
    _refresh();
  }

  void _onTourRequest() {
    if (mounted) _startTour();
  }

  void _onAppChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    _refresh();
    _update.check();
  }

  Future<void> _refresh() async {
    try {
      final off = !await Notifier.enabled();
      if (mounted && off != _notifOff) setState(() => _notifOff = off);
      // Monitor.run fetches the readings and also sends any notifications due.
      final states = await Monitor.run(app.store);
      if (mounted) setState(() {
        _states = states;
        _error = null;
      });
      _maybeStartTour(states);
      final warnings = await WarningsApi.load(app.store);
      if (mounted) setState(() => _latest = warnings.firstOrNull);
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
      TourStep(_levelsKey, s.t('t2t'), s.t('t2b')),
      TourStep(_helpKey, s.t('t4t'), s.t('t4b')),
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
    // The River levels tab lists every river; Home says how things stand.
    final levels = currentTab.value == 1;

    return Scaffold(
      appBar: AppBar(
        // A little taller, to hold the "safe" line under the name.
        toolbarHeight: 64,
        title: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          PageTitle(s.t(levels ? 'featureRivers' : 'appName')),
          if (levels && states != null && states.isNotEmpty && worst == FloodStatus.normal)
            FittedBox(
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
      body: Column(children: [
        Expanded(child: Stack(children: [RefreshIndicator(
        onRefresh: _refresh,
        // Not a lazy list: the tour needs every control to exist.
        child: SingleChildScrollView(
          key: ValueKey(levels), // each tab keeps its own scroll position
          physics: const AlwaysScrollableScrollPhysics(),
          padding: Dim.pagePadding,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (_error != null) _banner(Icons.cloud_off, _error!, FloodStatus.major.chip, FloodStatus.major.onChip),
          if (_error != null && states != null) const SizedBox(height: 12),
          if (states == null && _error == null)
            const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator())),
          // Without permission no alert can reach the person, so say so before anything else.
          if (_notifOff) ...[
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () async {
                await Notifier.requestPermissions();
                await _refresh();
              },
              child: _banner(Icons.notifications_off_outlined, s.t('notifOff'), FloodStatus.major.chip, FloodStatus.major.onChip),
            ),
            const SizedBox(height: 12),
          ],
          if (states != null) ...[
            if (_newest(states) case final at? when DateTime.now().difference(at).inHours >= 6) ...[
              _banner(Icons.schedule, s.f('staleWarn', {'t': _fmtTime(at)}), FloodStatus.alert.chip, FloodStatus.alert.ink),
              const SizedBox(height: 12),
            ],
            if (levels) ...[
              for (final st in states) _card(st),
              const SizedBox(height: 4),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                // Shares the river status picture and text straight away.
                onPressed: () => ShareCard.share(states, s, '${_statusSummary(states)}\n\n${_ad()}'),
                icon: const Icon(Icons.share_outlined),
                label: Text(s.t('shareStatus')),
              ),
            ] else ...[
              if (worst == FloodStatus.normal)
                KeyedSubtree(key: _bannerKey, child: _safePanel(states))
              else ...[
                KeyedSubtree(key: _bannerKey, child: _hero(states, worst)),
                if (worst.rank >= FloodStatus.major.rank) ...[
                  const SizedBox(height: Dim.gap),
                  FilledButton(
                    style: FilledButton.styleFrom(
                        backgroundColor: Palette.sos, minimumSize: const Size.fromHeight(52)),
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => CriticalScreen(deviceKey: states.first.station.deviceKey))),
                    child: Text(s.t('whatToDo')),
                  ),
                ],
              ],
              const SizedBox(height: Dim.gap),
              _tiles(states.length),
              if (_latest case final w?) ...[const SizedBox(height: Dim.gap), _latestWarning(w)],
              ValueListenableBuilder(
                valueListenable: _update.stage,
                builder: (context, stage, _) =>
                    SizedBox(height: stage == UpdateStage.none ? 0 : UpdateButton.clearance),
              ),
            ],
          ],
          ]),
        ),
      ),
          // Never beside a flood: then the only thing to act on is the water.
          if (!levels && states != null && worst.rank < FloodStatus.minor.rank)
            PositionedDirectional(end: Dim.page, bottom: 16, child: UpdateButton(_update)),
        ])),
        if (!levels) _dock(others, worst),
      ]),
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

  /// A row under the list, so it is always in reach and never covers a card: the other raised
  /// rivers, then "I am safe" and help once any river reaches Minor flood.
  Widget _dock(List<StationState> others, FloodStatus worst) {
    final s = app.s;
    final flood = worst.rank >= FloodStatus.minor.rank;
    if (others.isEmpty && !flood) return const SizedBox();
    return Container(
      decoration: BoxDecoration(color: Palette.card, border: Border(top: BorderSide(color: Palette.line))),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (others.isNotEmpty)
          Expanded(
            child: _roundButton(Icons.notifications_active_outlined, s.t('otherShort'), Palette.tint, Palette.blue,
                () => _showOthers(others), count: others.length),
          ),
        if (flood)
          Expanded(
            flex: 2,
            child: Row(key: _helpKey, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: _roundButton(Icons.favorite_outline, s.t('safeLabel'), const Color(0xFFC8E6C9),
                    const Color(0xFF1B5E20), () => _send('${s.t('safeText')}\n${s.t('safeSent')} $kAppLink')),
              ),
              Expanded(
                child: _roundButton(
                    Icons.sos, s.t('needHelp'), const Color(0xFFFFCDD2), const Color(0xFF8E1B1B), _getHelp),
              ),
            ]),
          ),
      ]),
    );
  }

  /// A small round button with its name underneath.
  Widget _roundButton(IconData icon, String label, Color fill, Color ink, VoidCallback onTap, {int? count}) {
    final avatar = CircleAvatar(radius: 24, backgroundColor: fill, child: Icon(icon, size: 24, color: ink));
    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(Dim.button),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            count == null
                ? avatar
                : Badge(
                    label: Text('$count'), backgroundColor: Palette.sos, textColor: Colors.white, child: avatar),
            const SizedBox(height: 4),
            Text(label,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, height: 1.25, fontWeight: FontWeight.w700, color: Palette.text)),
          ]),
        ),
      ),
    );
  }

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

  /// Home when nothing is wrong: one clear answer, and how fresh it is.
  Widget _safePanel(List<StationState> states) {
    final s = app.s;
    final at = _newest(states);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: FloodStatus.normal.chip, borderRadius: BorderRadius.circular(Dim.card)),
      child: Row(children: [
        CircleAvatar(
          radius: 30,
          backgroundColor: FloodStatus.normal.onChip,
          child: Icon(Icons.check_rounded, size: 36, color: FloodStatus.normal.chip),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.t('safeShort'),
                style: TextStyle(
                    fontSize: 20, height: 1.3, fontWeight: FontWeight.w800, color: FloodStatus.normal.onChip)),
            const SizedBox(height: 4),
            Text(
                at == null
                    ? s.f('watchingN', {'n': '${states.length}'})
                    : '${s.t('updated')} ${_fmtTime(at)}',
                style: TextStyle(fontSize: 13, height: 1.35, color: FloodStatus.normal.onChip)),
          ]),
        ),
      ]),
    );
  }

  /// Four shortcuts to the things people open the app for.
  Widget _tiles(int rivers) {
    final s = app.s;
    final nums = app.store.familyNumbers;
    Widget tile(String key, IconData icon, String label, VoidCallback onTap) => Expanded(
          child: Material(
            key: ValueKey(key),
            color: Palette.card,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(Dim.card), side: BorderSide(color: Palette.line)),
            child: InkWell(
              borderRadius: BorderRadius.circular(Dim.card),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  IconBadge(icon),
                  const SizedBox(height: 10),
                  Text(label, style: const TextStyle(fontSize: 14, height: 1.3, fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
          ),
        );
    // Both tiles in a row take the height of the taller one, however long the words are.
    Widget row(Widget a, Widget b) => IntrinsicHeight(
          child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, const SizedBox(width: Dim.gap), b]),
        );
    return Column(children: [
      KeyedSubtree(
        key: _levelsKey,
        child: row(
          tile('tile-levels', Icons.water_outlined, s.t('featureRivers'), () => currentTab.value = 1),
          tile('tile-warnings', Icons.campaign_outlined, s.t('navWarnings'), () => currentTab.value = 2),
        ),
      ),
      const SizedBox(height: Dim.gap),
      row(
        tile('tile-dmc', Icons.call_outlined, s.t('helpDmc'), () => launchUrl(Uri.parse('tel:117'))),
        nums.isEmpty
            ? tile('tile-family', Icons.family_restroom, s.t('familyLabel'), () => currentTab.value = 4)
            : tile('tile-family', Icons.family_restroom, s.t('callFamily'),
                () => launchUrl(Uri.parse('tel:${nums.first}'))),
      ),
    ]);
  }

  /// The newest DMC warning, so it is seen without opening its tab.
  Widget _latestWarning(OfficialWarning w) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 4),
        SectionTitle(app.s.t('latestWarning')),
        AppCard(
          key: const ValueKey('tile-latest'),
          onTap: () => currentTab.value = 2,
          child: Row(children: [
            const IconBadge(Icons.campaign_outlined),
            const SizedBox(width: 12),
            Expanded(
              child: Text(w.title, style: const TextStyle(fontSize: 15, height: 1.35, fontWeight: FontWeight.w700)),
            ),
            Icon(Icons.chevron_right, color: Palette.muted),
          ]),
        ),
      ]);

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
