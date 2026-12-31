import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../config.dart';
import '../services/app_update.dart';

/// The floating "Update" button on Home. Takes no space when there is nothing to update.
class UpdateButton extends StatelessWidget {
  final AppUpdate update;
  const UpdateButton(this.update, {super.key});

  /// Room to leave at the end of a page, so the button never hides the last row.
  static const clearance = 76.0;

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
          final (label, onPressed) = switch (stage) {
            UpdateStage.downloading => ('updLoading', null),
            UpdateStage.ready => ('updRestart', update.restart),
            _ => ('updBtn', _start),
          };
          return FloatingActionButton.extended(
            heroTag: null,
            tooltip: stage == UpdateStage.available ? s.t('updTitle') : null,
            backgroundColor: Palette.action,
            foregroundColor: Colors.white,
            onPressed: onPressed,
            icon: stage == UpdateStage.downloading
                ? const SizedBox.square(
                    dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                : Icon(stage == UpdateStage.ready ? Icons.restart_alt : Icons.download_rounded),
            // Shrinks rather than running off a small screen with large text.
            label: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width - 120),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(s.t(label), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
            ),
          );
        },
      );
}
