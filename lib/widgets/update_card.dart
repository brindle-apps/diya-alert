import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../config.dart';
import '../services/app_update.dart';
import '../theme.dart';
import 'common.dart';

/// "A new version is ready" on Home. Takes no space when there is nothing to say.
class UpdateCard extends StatelessWidget {
  final AppUpdate update;
  const UpdateCard(this.update, {super.key});

  Future<void> _start() async {
    if (!await update.start()) {
      await launchUrl(Uri.parse(kAppLink), mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<UpdateStage>(
        valueListenable: update.stage,
        builder: (context, stage, _) {
          if (stage == UpdateStage.none) return const SizedBox.shrink();
          final s = app.s;
          final (title, body) = switch (stage) {
            UpdateStage.downloading => ('updLoading', 'updLoadingBody'),
            UpdateStage.ready => ('updReady', 'updReadyBody'),
            _ => ('updTitle', 'updBody'),
          };
          return Padding(
            padding: const EdgeInsets.only(bottom: Dim.gap),
            child: AppCard(
              border: Palette.blue,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const IconBadge(Icons.system_update_outlined),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s.t(title), style: const TextStyle(fontSize: 16, height: 1.3, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(s.t(body), style: TextStyle(fontSize: 14, height: 1.4, color: Palette.muted)),
                    ]),
                  ),
                ]),
                const SizedBox(height: 12),
                if (stage == UpdateStage.downloading) const LinearProgressIndicator(),
                if (stage == UpdateStage.ready)
                  FilledButton(onPressed: update.restart, child: Text(s.t('updRestart'))),
                if (stage == UpdateStage.available)
                  // Side by side when they fit, one above the other when the words are long.
                  OverflowBar(
                    alignment: MainAxisAlignment.end,
                    overflowAlignment: OverflowBarAlignment.end,
                    spacing: 8,
                    children: [
                      TextButton(onPressed: update.later, child: Text(s.t('notNow'))),
                      FilledButton(onPressed: _start, child: Text(s.t('updBtn'))),
                    ],
                  ),
              ]),
            ),
          );
        },
      );
}
