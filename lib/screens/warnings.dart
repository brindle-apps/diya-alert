import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../widgets/app_nav_bar.dart';
import '../data/warnings.dart';
import '../services/notifications.dart';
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

  @override
  Widget build(BuildContext context) {
    final s = app.s;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('warnings'), style: const TextStyle(fontWeight: FontWeight.w700))),
      bottomNavigationBar: AppNavBar(selected: 1, onSelect: (i) => goToTab(context, i)),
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
              Text(s.t('warningsSub'), style: const TextStyle(color: Palette.muted, height: 1.4)),
              const SizedBox(height: 14),
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: Text(s.t('noWarnings'), textAlign: TextAlign.center)),
                ),
              for (final w in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: w.mentions(rivers) ? const Color(0xFFC21F1F) : Palette.line, width: w.mentions(rivers) ? 2 : 1)),
                    child: ListTile(
                      minVerticalPadding: 14,
                      leading: Icon(Icons.warning_amber_rounded,
                          color: w.level == 'red' ? const Color(0xFFC21F1F) : w.level == 'orange' ? const Color(0xFFE06A00) : w.mentions(rivers) ? const Color(0xFFC21F1F) : const Color(0xFFB58100), size: 30),
                      title: Text(w.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text([
                        if (w.level.isNotEmpty) '${w.level[0].toUpperCase()}${w.level.substring(1)}',
                        _when(w.time),
                        if (w.mentions(rivers)) s.t('yourRiver'),
                      ].where((e) => e.isNotEmpty).join('  ·  ')),
                      trailing: const Icon(Icons.open_in_new, size: 20),
                      onTap: () => launchUrl(Uri.parse(w.pdf), mode: LaunchMode.externalApplication),
                    ),
                  ),
                ),
              if (list.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(s.t('warningsSource'), style: const TextStyle(color: Palette.muted, fontSize: 12, height: 1.4)),
                ),
            ]);
          },
        ),
      ),
    );
  }
}
