import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../data/warnings.dart';
import '../models/station.dart';
import '../services/notifications.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Every official DMC warning, newest first, for everyone: warnings for the rivers the person
/// watches are marked. Each opens the DMC's own PDF.
class WarningsScreen extends StatefulWidget {
  const WarningsScreen({super.key});

  @override
  State<WarningsScreen> createState() => _WarningsScreenState();
}

class _WarningsScreenState extends State<WarningsScreen> {
  late Future<(List<OfficialWarning>, List<String>)> _f;

  @override
  void initState() {
    super.initState();
    _f = _load();
  }

  Future<(List<OfficialWarning>, List<String>)> _load() async {
    final w = await WarningsApi.load(app.store);
    var rivers = <String>[];
    try {
      rivers = (await app.repo.watchedStations()).map((s) => s.region).toList();
    } catch (_) {}
    await Notifier.acknowledgeWarnings(w.map((e) => e.id));
    if (w.isNotEmpty) {
      await app.store.p.setString('warnings_seen', w.first.id);
    }
    return (w, rivers);
  }

  String _when(DateTime? t) {
    if (t == null) return '';
    final l = t.toUtc().add(const Duration(hours: 5, minutes: 30));
    String two(int n) => n.toString().padLeft(2, '0');
    return '${l.year}-${two(l.month)}-${two(l.day)}  ${two(l.hour)}:${two(l.minute)}';
  }

  Widget _tile(OfficialWarning w, bool mine) {
    final s = app.s;
    // A withdrawal is news that a warning has ended, so it does not get a danger colour.
    final ended = w.title.toLowerCase().startsWith('withdrawal');
    final tone = ended
        ? FloodStatus.normal
        : switch (w.level) {
            'red' => FloodStatus.major,
            'orange' => FloodStatus.minor,
            _ => mine ? FloodStatus.major : FloodStatus.alert,
          };
    return Padding(
      padding: const EdgeInsets.only(bottom: Dim.gap),
      child: AppCard(
        border: mine ? tone.strong : null,
        borderWidth: mine ? 2 : 1,
        onTap: () => launchUrl(Uri.parse(w.pdf), mode: LaunchMode.externalApplication),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          IconBadge(ended ? Icons.task_alt : Icons.warning_amber_rounded, color: tone.ink, background: tone.chip),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(w.title, style: const TextStyle(fontSize: 16, height: 1.35, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(_when(w.time), style: TextStyle(fontSize: 13, color: Palette.muted)),
              if (w.level.isNotEmpty || mine) ...[
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  if (w.level.isNotEmpty)
                    _tag('${w.level[0].toUpperCase()}${w.level.substring(1)}', tone.chip, tone.ink),
                  if (mine) _tag(s.t('yourRiver'), Palette.tint, Palette.blue),
                ]),
              ],
            ]),
          ),
          const SizedBox(width: 8),
          Icon(Icons.open_in_new, size: 20, color: Palette.muted),
        ]),
      ),
    );
  }

  Widget _tag(String text, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
        child: Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: fg)),
      );

  @override
  Widget build(BuildContext context) {
    final s = app.s;
    return Scaffold(
      appBar: AppBar(title: PageTitle(s.t('warnings'))),
      body: RefreshIndicator(
        onRefresh: () async {
          setState(() => _f = _load());
          await _f;
        },
        child: FutureBuilder<(List<OfficialWarning>, List<String>)>(
          future: _f,
          builder: (context, snap) {
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final (list, rivers) = snap.data!;
            return ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
              Text(s.t('warningsSub'), style: TextStyle(color: Palette.muted, height: 1.4)),
              const SizedBox(height: 14),
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Column(children: [
                    CircleAvatar(
                      radius: 32,
                      backgroundColor: FloodStatus.normal.chip,
                      child: Icon(Icons.verified_user_outlined, size: 32, color: FloodStatus.normal.ink),
                    ),
                    const SizedBox(height: 16),
                    Text(s.t('noWarnings'),
                        textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, height: 1.5)),
                  ]),
                ),
              for (final w in list) _tile(w, w.mentions(rivers)),
              if (list.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(s.t('warningsSource'), style: TextStyle(color: Palette.muted, fontSize: 12, height: 1.4)),
                ),
            ]);
          },
        ),
      ),
    );
  }
}
