import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../config.dart';
import '../services/app_update.dart';

/// The round update button on Home, with a red dot while it waits for a tap. Takes no space when there is nothing to update.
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
          final button = SizedBox.square(
            dimension: 52,
            child: FloatingActionButton(
              heroTag: null,
              shape: const CircleBorder(),
              tooltip: s.t(label), // also what a screen reader says: the button has no word on it
              backgroundColor: Palette.action,
              foregroundColor: Colors.white,
              onPressed: onPressed,
              child: stage == UpdateStage.downloading
                  ? const SizedBox.square(
                      dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                  : Icon(stage == UpdateStage.ready ? Icons.restart_alt : Icons.download_rounded),
            ),
          );
          if (onPressed == null) return button; // nothing to do while it downloads
          return Stack(clipBehavior: Clip.none, children: [
            button,
            PositionedDirectional(
              top: 0,
              end: 0,
              child: IgnorePointer(
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: Palette.sos,
                    shape: BoxShape.circle,
                    border: Border.all(color: Palette.bg, width: 2),
                  ),
                ),
              ),
            ),
          ]);
        },
      );
}
