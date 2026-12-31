import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../l10n/place_names.dart';
import '../config.dart';
import '../models/station.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Page opened by tapping an Alert or Minor notification: coloured band, the river,
/// what to do, and one OK button.
class AlertPage extends StatefulWidget {
  final FloodStatus status;
  final String deviceKey;
  const AlertPage({super.key, required this.status, required this.deviceKey});

  @override
  State<AlertPage> createState() => _AlertPageState();
}

class _AlertPageState extends State<AlertPage> {
  StationState? _st;

  @override
  void initState() {
    super.initState();
    () async {
      try {
        final all = await app.repo.stations();
        final st = await app.repo.state(all.firstWhere((s) => s.deviceKey == widget.deviceKey));
        if (mounted) setState(() => _st = st);
      } catch (_) {}
    }();
  }

  @override
  Widget build(BuildContext context) {
    final s = app.s;
    final status = _st?.status ?? widget.status;
    final st = _st;
    return Scaffold(
      backgroundColor: Palette.bg,
      // The band scrolls with the rest, so long text still fits on a small phone.
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                Container(
                  width: double.infinity,
                  color: status.chip,
                  padding: EdgeInsets.fromLTRB(Dim.page, MediaQuery.of(context).padding.top + 24, Dim.page, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: status.onChip,
                        child: Icon(Icons.warning_amber_rounded, color: status.chip, size: 30),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        s.status(status).toUpperCase(),
                        style: TextStyle(
                          color: status.onChip,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        s.action(status),
                        style: TextStyle(color: status.onChip, fontSize: 24, fontWeight: FontWeight.w700, height: 1.25),
                      ),
                    ],
                  ),
                ),
                if (st != null)
                  Padding(
                    padding: const EdgeInsets.all(Dim.page),
                    child: AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${st.station.riverL} · ${st.station.placeL}',
                            style: TextStyle(color: Palette.muted, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 10,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [LevelText(st.level), TrendLabel(st.ratePerHour)],
                          ),
                          if (st.level != null) ...[
                            const SizedBox(height: 12),
                            LevelBar(station: st.station, level: st.level!),
                          ],
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(Dim.page, 12, Dim.page, 16),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(56),
                        backgroundColor: status.ink,
                        foregroundColor: Palette.dark ? status.chip : Colors.white,
                      ),
                      onPressed: () => Navigator.of(context).maybePop(),
                      child: Text(s.t('ok'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        side: BorderSide(color: status.ink, width: 2),
                        foregroundColor: status.ink,
                      ),
                      onPressed: () {
                        final text = '${s.t('safeText')}\n${s.t('safeSent')} $kAppLink'.replaceAll('*', '');
                        launchUrl(
                          Uri.parse('sms:${app.store.familyNumbers.join(',')}?body=${Uri.encodeComponent(text)}'),
                        );
                      },
                      child: Text(s.t('tellFamily'), textAlign: TextAlign.center),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
