import 'dart:async';

import 'package:flutter/material.dart';

import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../l10n/place_names.dart';
import '../config.dart';
import '../models/station.dart';
import '../services/home_widget.dart';
import '../theme.dart';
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
        titleSpacing: 4,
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
          Text(s.f('gauge', {'p': station.placeL}), style: TextStyle(fontSize: 13, color: Palette.muted)),
        ]),
      ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(padding: Dim.pagePadding, children: [
          AppCard(
            border: _st.status == FloodStatus.normal ? null : _st.status.strong,
            borderWidth: _st.status == FloodStatus.normal ? 1 : 2,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (level != null) StatusChip(_st.status, large: true),
                  if (level != null) TrendLabel(_st.ratePerHour),
                ],
              ),
              const SizedBox(height: 12),
              Text(s.t('nowLabel'), style: TextStyle(fontSize: 13, color: Palette.muted)),
              LevelText(level, size: 44),
              Text(
                _st.latest == null ? (_st.error ?? s.t('noData')) : '${s.t('updated')} ${ago(_st.latest!.time)}',
                style: TextStyle(fontSize: 13, color: Palette.muted),
              ),
              if (level != null) ...[
                const SizedBox(height: 16),
                LevelBar(station: station, level: level),
              ],
            ]),
          ),
          const SizedBox(height: Dim.section),
          SectionTitle(s.t('lastReadings')),
          AppCard(padding: const EdgeInsets.all(16), child: LevelChart(_st)),
          const SizedBox(height: Dim.section),
          SectionTitle(s.t('whatLevelsMean')),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              for (final l in station.levels) ...[
                if (l != station.levels.first) const Divider(),
                // The stage the river is at now is tinted.
                Container(
                  color: level != null && l.status == _st.status ? l.status.chip : null,
                  padding: const EdgeInsets.all(16),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      width: 6,
                      height: 40,
                      decoration: BoxDecoration(color: l.status == _st.status ? l.status.onChip : l.status.strong, borderRadius: BorderRadius.circular(3)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${s.status(l.status)} · ${l.value} m',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: l.status == _st.status ? l.status.onChip : l.status.ink)),
                        const SizedBox(height: 4),
                        Text(s.action(l.status), style: TextStyle(height: 1.4, color: Palette.text)),
                      ]),
                    ),
                  ]),
                ),
              ],
            ]),
          ),
          const SizedBox(height: Dim.gap),
          AppCard(
            padding: EdgeInsets.zero,
            child: SwitchListTile(
              secondary: const IconBadge(Icons.notifications_active_outlined),
              title: Text(s.t('notifyThis')),
              subtitle: Text(s.t('fromAlert')),
              value: watched,
              onChanged: (v) async {
                final keys = {...app.store.watched};
                v ? keys.add(station.deviceKey) : keys.remove(station.deviceKey);
                await app.store.setWatched(keys.toList());
                unawaited(updateHomeWidget(app.store, repo: app.repo));
                setState(() {});
              },
            ),
          ),
        ]),
      ),
    );
  }
}
