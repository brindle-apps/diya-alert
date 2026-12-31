import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = app.s;
    Widget langButton(String label, String sub, String code, {bool primary = false}) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(58),
            backgroundColor: primary ? Colors.white : Colors.transparent,
            foregroundColor: primary ? Palette.navy : Colors.white,
            side: BorderSide(color: primary ? Colors.white : const Color(0xFF6F8BB0), width: 2),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
          onPressed: () => app.setLanguage(code),
          child: Row(
            children: [
              Text(label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              const Spacer(),
              Text(
                sub,
                style: TextStyle(fontSize: 13, color: primary ? const Color(0xFF4A5A70) : const Color(0xFF8FA6C4)),
              ),
            ],
          ),
        ),
      ),
    );

    return Scaffold(
      backgroundColor: Palette.navy,
      body: SafeArea(
        // Fills the screen, and scrolls when large text needs more room.
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(Dim.page, 40, Dim.page, 24),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight - 64),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Image.asset('assets/logo.png', width: 72, height: 72),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      s.t('appName'),
                      style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    Text(s.t('tagline'), style: const TextStyle(color: Color(0xFFC9D6E8), fontSize: 17, height: 1.5)),
                    const Spacer(),
                    const SizedBox(height: 32),
                    Text(
                      s.t('chooseLanguage').toUpperCase(),
                      style: const TextStyle(
                        color: Color(0xFF8FA6C4),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 12),
                    langButton('සිංහල', 'Sinhala', 'si', primary: true),
                    langButton('தமிழ்', 'Tamil', 'ta'),
                    langButton('English', '', 'en'),
                    const SizedBox(height: 8),
                    Center(
                      child: Text(
                        s.t('warningsSource'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Color(0xFF8FA6C4), fontSize: 13, height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
