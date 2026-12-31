import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../l10n/place_names.dart';
import '../config.dart';
import '../models/station.dart';
import '../services/notifications.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Full-screen "what to do now" page, opened from a Major/Critical alarm or the home card.
class CriticalScreen extends StatefulWidget {
  final String deviceKey;
  const CriticalScreen({super.key, required this.deviceKey});

  @override
  State<CriticalScreen> createState() => _CriticalScreenState();
}

class _CriticalScreenState extends State<CriticalScreen> {
  StationState? _st;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final all = await app.repo.stations();
      final station = all.firstWhere((s) => s.deviceKey == widget.deviceKey);
      final st = await app.repo.state(station);
      if (mounted) setState(() => _st = st);
    } catch (_) {}
  }

  Future<void> _open(Uri uri) async {
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(app.s.t('cantOpen'))));
    }
  }

  Future<void> _tellFamily() async {
    final nums = app.store.familyNumbers;
    final where = _st == null ? '' : ' (${_st!.station.placeL})';
    final lvl = _st?.level == null ? '' : ' ${fmtM(_st!.level!)}';
    final body = Uri.encodeComponent("I'm safe$where.$lvl\n\n${app.s.t('adLine')} $kAppLink");
    await _open(Uri.parse('sms:${nums.join(',')}?body=$body'));
  }

  @override
  Widget build(BuildContext context) {
    final s = app.s;
    final st = _st;
    final status = st?.status ?? FloodStatus.major;
    final bg = status == FloodStatus.critical ? const Color(0xFF8E0E0E) : const Color(0xFFB01A1A);
    const pale = Color(0xFFFFD9D9);

    Widget step(int n, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 13,
            backgroundColor: bg,
            child: Text(
              '$n',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: TextStyle(color: Palette.text, fontSize: 16, height: 1.4)),
          ),
        ],
      ),
    );

    return Scaffold(
      // Red marks the warning itself; the steps and buttons sit on a calm background.
      backgroundColor: Palette.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(Dim.page, 16, Dim.page, 24),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(Dim.card)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: Colors.white,
                      child: Icon(Icons.warning_amber_rounded, color: bg, size: 30),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        s.status(status).toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  s.action(status),
                  style: const TextStyle(color: Colors.white, fontSize: 30, height: 1.25, fontWeight: FontWeight.w800),
                ),
                if (s.lang != 'si') ...[
                  const SizedBox(height: 8),
                  const Text(
                    'වහාම උස් ස්ථානයකට යන්න',
                    style: TextStyle(color: pale, fontSize: 17, fontWeight: FontWeight.w600),
                  ),
                ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (st != null && st.level != null)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Palette.card,
                  border: Border.all(color: Palette.line),
                  borderRadius: BorderRadius.circular(Dim.button),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${st.station.riverL} · ${st.station.placeL}',
                      style: TextStyle(color: Palette.muted, fontSize: 14),
                    ),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 14,
                      children: [
                        LevelText(st.level),
                        if (st.ratePerHour != null && st.ratePerHour! > 0.02)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.arrow_upward, color: Palette.text, size: 18),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  '${s.t('rising')} ${st.ratePerHour!.toStringAsFixed(1)} m/hr',
                                  style: TextStyle(
                                    color: Palette.text,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            step(1, s.t('step1')),
            step(2, s.t('step2')),
            step(3, s.t('step3')),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(62),
                  backgroundColor: Palette.sos,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Dim.button)),
                ),
                icon: const Icon(Icons.notifications_off, size: 26),
                label: Text(s.t('stopAlarm'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                onPressed: () async {
                  await Notifier.acknowledge(widget.deviceKey);
                  await app.store.p.setString('ack_${widget.deviceKey}', 'major');
                  if (context.mounted) Navigator.of(context).maybePop();
                },
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                icon: const Icon(Icons.place_outlined),
                label: Text(s.t('shelter'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                onPressed: () =>
                    _open(Uri.parse('https://www.google.com/maps/search/?api=1&query=safety+centre+near+me')),
              ),
            ),
            const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _outline(s.t('callHelp'), () => _open(Uri.parse('tel:117')))),
                  const SizedBox(width: 12),
                  Expanded(child: _outline(s.t('imSafe'), _tellFamily)),
                ],
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => _open(Uri.parse('tel:0112136222')),
              child: Text(
                s.t('busy117'),
                textAlign: TextAlign.center,
                style: TextStyle(color: Palette.muted),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _outline(String label, VoidCallback onTap) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 56),
    child: OutlinedButton(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Dim.button)),
      ),
      onPressed: onTap,
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
  );
}
