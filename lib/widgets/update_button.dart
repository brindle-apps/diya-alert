import 'package:flutter/material.dart';

import '../app_state.dart';
import '../services/app_update.dart';
import '../theme.dart';

/// The round update button on Home, with a label beside it that says what it is for, and a red dot
/// while it waits for a tap. Takes no space when there is nothing to update.
class UpdateButton extends StatelessWidget {
  final AppUpdate update;
  const UpdateButton(this.update, {super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<UpdateStage>(
        valueListenable: update.stage,
        builder: (context, stage, _) {
          if (stage == UpdateStage.none) return const SizedBox.shrink();
          final s = app.s;
          final (action, onTap) = switch (stage) {
            UpdateStage.downloading => ('updLoading', null),
            UpdateStage.ready => ('updRestart', update.restart),
            _ => ('updBtn', update.startOrOpenStore),
          };
          // The label and the circle are one button, for a finger and for a screen reader.
          return MergeSemantics(
            child: Semantics(
              button: true,
              enabled: onTap != null,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(child: _label(s.t('updNew'), s.t(action))),
                  const SizedBox(width: 10),
                  _circle(stage),
                ]),
              ),
            ),
          );
        },
      );

  Widget _label(String title, String action) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: Palette.card,
          borderRadius: BorderRadius.circular(Dim.button),
          border: Border.all(color: Palette.blue, width: 1.5),
          boxShadow: const [BoxShadow(color: Color(0x2B0F172A), blurRadius: 12, offset: Offset(0, 4))],
        ),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style: TextStyle(fontSize: 14, height: 1.3, fontWeight: FontWeight.w700, color: Palette.text)),
          Text(action,
              style: TextStyle(fontSize: 14, height: 1.3, fontWeight: FontWeight.w700, color: Palette.blue)),
        ]),
      );

  Widget _circle(UpdateStage stage) => Stack(clipBehavior: Clip.none, children: [
        Container(
          width: 52,
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Palette.action,
            shape: BoxShape.circle,
            boxShadow: const [BoxShadow(color: Color(0x400F172A), blurRadius: 12, offset: Offset(0, 4))],
          ),
          child: stage == UpdateStage.downloading
              ? const SizedBox.square(
                  dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
              : Icon(stage == UpdateStage.ready ? Icons.restart_alt : Icons.download_rounded, color: Colors.white),
        ),
        if (stage != UpdateStage.downloading) // nothing to do while it downloads
          PositionedDirectional(
            top: 0,
            end: 0,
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
      ]);
}
