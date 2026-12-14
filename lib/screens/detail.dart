import 'package:flutter/material.dart';

import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../l10n/place_names.dart';
import '../config.dart';
import '../models/station.dart';
import '../widgets/common.dart';

class DetailScreen extends StatefulWidget {
  final StationState state;
  const DetailScreen({super.key, required this.state});

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  late StationState _st = widget.state;

  Future<void> _reload() async {
    final st = await app.repo.state(_st.station);
    if (mounted) setState(() => _st = st);
  }

  @override
  Widget build(BuildContext context) {
    final s = app.s;
    final station = _st.station;
    final level = _st.level;
    final watched = app.store.watched.contains(station.deviceKey);

    return Scaffold(
      appBar: AppBar(
        actions: [
          if (level != null)
            IconButton(
              tooltip: s.t('share'),
              icon: const Icon(Icons.share_outlined),
              onPressed: () {
                final text = s.f('shareText', {
                  'river': station.riverL,
                  'place': station.placeL,
                  'status': s.status(_st.status),
                  'lv': fmtM(level),
                }) + '\n\n${s.t('adLine')} $kAppLink';
                launchUrl(Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}'),
                    mode: LaunchMode.externalApplication);
              },
            ),
        ],
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(station.riverL, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 20)),
          Text(s.f('gauge', {'p': station.placeL}), style: const TextStyle(fontSize: 13, color: Palette.muted)),
        ]),
      ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
          _box(Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.t('nowLabel'), style: const TextStyle(fontSize: 13, color: Palette.muted)),
                Text(level == null ? '—' : fmtM(level),
                    style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w700)),
                Text(
                  _st.latest == null ? (_st.error ?? s.t('noData')) : '${s.t('updated')} ${ago(_st.latest!.time)}',
                  style: const TextStyle(fontSize: 13, color: Palette.muted),
                ),
              ]),
            ),
            if (level != null)
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                StatusChip(_st.status, large: true),
                const SizedBox(height: 8),
                TrendLabel(_st.ratePerHour),
              ]),
          ])),
          const SizedBox(height: 14),
          _box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.t('lastReadings'), style: const TextStyle(fontSize: 13, color: Palette.muted)),
            const SizedBox(height: 8),
            LevelChart(_st),
          ])),
          const SizedBox(height: 18),
          Text(s.t('whatLevelsMean'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          _box(
            Column(children: [
              for (final l in station.levels)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(
                      width: 64,
                      child: Text('${l.value} m',
                          style: TextStyle(fontWeight: FontWeight.w700, color: l.status.strong)),
                    ),
                    Expanded(
                      child: Text.rich(TextSpan(children: [
                        TextSpan(text: s.status(l.status), style: const TextStyle(fontWeight: FontWeight.w700)),
                        TextSpan(text: ' · ${s.action(l.status)}'),
                      ])),
                    ),
                  ]),
                ),
            ]),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          ),
          const SizedBox(height: 14),
          _box(
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(s.t('notifyThis'), style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(s.t('fromAlert')),
              value: watched,
              onChanged: (v) async {
                final keys = {...app.store.watched};
                v ? keys.add(station.deviceKey) : keys.remove(station.deviceKey);
                await app.store.setWatched(keys.toList());
                setState(() {});
              },
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16),
          ),
        ]),
      ),
    );
  }

  Widget _box(Widget child, {EdgeInsets padding = const EdgeInsets.all(16)}) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Palette.line),
        ),
        child: child,
      );
}
