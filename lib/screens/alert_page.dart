import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../l10n/place_names.dart';
import '../config.dart';
import '../models/station.dart';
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
      backgroundColor: Colors.white,
      body: Column(children: [
        Container(
          width: double.infinity,
          color: status.chip,
          padding: EdgeInsets.fromLTRB(24, MediaQuery.of(context).padding.top + 28, 24, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CircleAvatar(
                radius: 28,
                backgroundColor: status.strong,
                child: const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 30)),
            const SizedBox(height: 14),
            Text(s.status(status).toUpperCase(),
                style: TextStyle(color: status.ink, fontWeight: FontWeight.w700, letterSpacing: 1)),
            const SizedBox(height: 4),
            Text(s.action(status),
                style: TextStyle(color: status.ink, fontSize: 24, fontWeight: FontWeight.w700, height: 1.25)),
          ]),
        ),
        Expanded(
          child: ListView(padding: const EdgeInsets.all(24), children: [
            if (st != null)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16), border: Border.all(color: Palette.line)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${st.station.riverL} · ${st.station.placeL}',
                      style: const TextStyle(color: Palette.muted, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Wrap(spacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Text(st.level == null ? '—' : fmtM(st.level!),
                        style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700)),
                    TrendLabel(st.ratePerHour),
                  ]),
                ]),
              ),
          ]),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            child: Column(children: [
              SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: status.ink, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: Text(s.t('ok'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                      side: BorderSide(color: status.ink, width: 2),
                      foregroundColor: status.ink,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  onPressed: () {
                    final text = '${s.t('safeText')}\n${s.t('safeSent')} $kAppLink'.replaceAll('*', '');
                    launchUrl(Uri.parse('sms:${app.store.familyNumbers.join(',')}?body=${Uri.encodeComponent(text)}'));
                  },
                  child: Text(s.t('tellFamily')),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
