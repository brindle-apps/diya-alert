import 'package:flutter/material.dart';

import '../app_state.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = app.s;
    Widget langButton(String label, String sub, String code, {bool primary = false}) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: SizedBox(
            height: 56,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                backgroundColor: primary ? Colors.white : Colors.transparent,
                foregroundColor: primary ? Palette.navy : Colors.white,
                side: BorderSide(color: primary ? Colors.white : const Color(0xFF3A5578), width: 2),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                padding: const EdgeInsets.symmetric(horizontal: 20),
              ),
              onPressed: () => app.setLanguage(code),
              child: Row(children: [
                Text(label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                const Spacer(),
                Text(sub, style: TextStyle(fontSize: 13, color: primary ? Palette.muted : const Color(0xFF8FA6C4))),
              ]),
            ),
          ),
        );

    return Scaffold(
      backgroundColor: Palette.navy,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 40, 28, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(color: Palette.blue, borderRadius: BorderRadius.circular(18)),
              child: const Icon(Icons.water_drop_outlined, color: Colors.white, size: 36),
            ),
            const SizedBox(height: 20),
            Text(s.t('appName'),
                style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            Text(s.t('tagline'), style: const TextStyle(color: Color(0xFFC9D6E8), fontSize: 17, height: 1.5)),
            const Spacer(),
            Text(s.t('chooseLanguage').toUpperCase(),
                style: const TextStyle(
                    color: Color(0xFF8FA6C4), fontSize: 13, fontWeight: FontWeight.w600, letterSpacing: 0.8)),
            const SizedBox(height: 12),
            langButton('සිංහල', 'Sinhala', 'si', primary: true),
            langButton('தமிழ்', 'Tamil', 'ta'),
            langButton('English', '', 'en'),
            const SizedBox(height: 8),
            const Center(
              child: Text('River levels from the Disaster Management Centre',
                  style: TextStyle(color: Color(0xFF8FA6C4), fontSize: 12)),
            ),
          ]),
        ),
      ),
    );
  }
}
