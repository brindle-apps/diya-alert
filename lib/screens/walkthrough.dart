import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';

/// One stop of the tour: the widget to highlight and what to say about it.
class TourStep {
  final GlobalKey target;
  final String title;
  final String body;
  const TourStep(this.target, this.title, this.body);
}

/// Guided tour: dims the screen and highlights the real controls one at a time.
/// It is a normal route, so a flood alert opened from a notification appears above it.
Future<void> showTour(BuildContext context, List<TourStep> steps) => showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.transparent,
      pageBuilder: (_, __, ___) => _Tour(steps),
    );

class _Tour extends StatefulWidget {
  final List<TourStep> steps;
  const _Tour(this.steps);

  @override
  State<_Tour> createState() => _TourState();
}

class _TourState extends State<_Tour> {
  int _i = 0;
  Rect? _hole;

  @override
  void initState() {
    super.initState();
    _show(0);
  }

  Future<void> _show(int i) async {
    final target = widget.steps[i].target.currentContext;
    if (target != null) await Scrollable.ensureVisible(target, alignment: 0.5);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = widget.steps[i].target.currentContext?.findRenderObject() as RenderBox?;
      setState(() {
        _i = i;
        _hole = box == null || !box.attached ? null : (box.localToGlobal(Offset.zero) & box.size).inflate(4);
      });
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  @override
  Widget build(BuildContext context) {
    final s = app.s;
    final step = widget.steps[_i];
    final last = _i == widget.steps.length - 1;
    final screen = MediaQuery.of(context).size;
    final pad = MediaQuery.of(context).padding;
    final hole = _hole;
    // Put the note on whichever side of the highlight has more room.
    final below = hole == null || screen.height - hole.bottom >= hole.top;
    final room = hole == null
        ? screen.height * 0.6
        : (below ? screen.height - hole.bottom - pad.bottom : hole.top - pad.top) - 24;

    final note = ConstrainedBox(
      constraints: BoxConstraints(maxHeight: room < 180 ? 180 : room),
      child: Material(
        color: Palette.raised,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Dim.card),
          side: BorderSide(color: Palette.line),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('${_i + 1} / ${widget.steps.length}',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Palette.blue)),
            const SizedBox(height: 6),
            Text(step.title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Palette.text)),
            const SizedBox(height: 8),
            Text(step.body, style: TextStyle(fontSize: 14, height: 1.5, color: Palette.muted)),
            const SizedBox(height: 10),
            Row(children: [
              TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s.t('wSkip'))),
              const Spacer(),
              FilledButton(
                onPressed: last ? () => Navigator.of(context).pop() : () => _show(_i + 1),
                child: Text(s.t(last ? 'wStart' : 'wNext')),
              ),
            ]),
          ]),
        ),
      ),
    );

    return Stack(children: [
      Positioned.fill(child: CustomPaint(painter: _Dim(hole))),
      Positioned(
        left: Dim.page,
        right: Dim.page,
        top: hole == null ? screen.height * 0.25 : (below ? hole.bottom + 12 : null),
        bottom: hole != null && !below ? screen.height - hole.top + 12 : null,
        child: note,
      ),
    ]);
  }
}

class _Dim extends CustomPainter {
  final Rect? hole;
  const _Dim(this.hole);

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size);
    final h = hole;
    if (h != null) path.addRRect(RRect.fromRectAndRadius(h, const Radius.circular(16)));
    canvas.drawPath(path, Paint()..color = const Color(0xA80F1B2D));
    if (h != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(h, const Radius.circular(16)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0xFF4C9AFF),
      );
    }
  }

  @override
  bool shouldRepaint(_Dim old) => old.hole != hole;
}
