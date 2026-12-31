import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = app.s;

    // What the app does, as three icons with short names.
    Widget feature(IconData icon, String label) => Expanded(
          child: Column(children: [
            IconBadge(icon),
            const SizedBox(height: 8),
            Text(label,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, height: 1.3, fontWeight: FontWeight.w600, color: Palette.text)),
          ]),
        );

    Widget langButton(String label, String code, {bool primary = false}) {
      final text = Text(label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700));
      const size = Size.fromHeight(56);
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: primary
            ? FilledButton(
                style: FilledButton.styleFrom(minimumSize: size), onPressed: () => app.setLanguage(code), child: text)
            : OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: size, backgroundColor: Palette.card),
                onPressed: () => app.setLanguage(code),
                child: text),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: Palette.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.center,
              colors: [Palette.tint, Palette.bg],
            ),
          ),
          child: SafeArea(
            // Fills the screen, and scrolls when large text needs more room.
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(Dim.page, 40, Dim.page, 12),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight - 52),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(28),
                            child: Image.asset('assets/logo.png', width: 112, height: 112),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(s.t('appName'),
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Palette.text, fontSize: 32, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 8),
                        Text(s.t('tagline'),
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Palette.muted, fontSize: 16, height: 1.5)),
                        const SizedBox(height: 28),
                        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          feature(Icons.water_outlined, s.t('featureRivers')),
                          feature(Icons.notifications_active_outlined, s.t('riverAlerts')),
                          feature(Icons.family_restroom, s.t('featureFamily')),
                        ]),
                        const Spacer(),
                        const SizedBox(height: 28),
                        Text(s.t('chooseLanguage'),
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Palette.muted, fontSize: 14, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 12),
                        langButton('සිංහල', 'si', primary: true),
                        langButton('தமிழ்', 'ta'),
                        langButton('English', 'en'),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
