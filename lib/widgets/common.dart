import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models/station.dart';

class StatusChip extends StatelessWidget {
  final FloodStatus status;
  final bool large;
  const StatusChip(this.status, {super.key, this.large = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: large ? 12 : 10, vertical: large ? 6 : 5),
      decoration: BoxDecoration(color: status.chip, borderRadius: BorderRadius.circular(10)),
      child: Text(app.s.status(status),
          style: TextStyle(color: status.ink, fontWeight: FontWeight.w700, fontSize: large ? 14 : 13)),
    );
  }
}

/// Horizontal bar: coloured bands for each stage, a marker for the current level.
class LevelBar extends StatelessWidget {
  final Station station;
  final double level;
  const LevelBar({super.key, required this.station, required this.level});

  @override
  Widget build(BuildContext context) {
    final max = station.maxLevel <= 0 ? 12.0 : station.maxLevel;
    final stops = <(double, FloodStatus)>[(0.0, FloodStatus.normal), ...station.levels.map((l) => (l.value, l.status))];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: 20,
        child: LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth;
          final bands = <Widget>[];
          for (var i = 0; i < stops.length; i++) {
            final from = stops[i].$1.clamp(0, max) / max;
            final to = (i + 1 < stops.length ? stops[i + 1].$1 : max).clamp(0, max) / max;
            bands.add(Positioned(
              left: w * from,
              width: (w * (to - from)).clamp(0, w).toDouble(),
              top: 4,
              height: 12,
              child: Container(color: stops[i].$2.strong.withValues(alpha: 0.35)),
            ));
          }
          final x = (w * (level.clamp(0, max) / max) - 2).clamp(0, w - 4).toDouble();
          return Stack(children: [
            Positioned.fill(
              top: 4,
              bottom: 4,
              child: ClipRRect(borderRadius: BorderRadius.circular(6), child: Stack(children: bands)),
            ),
            Positioned(
                left: x,
                top: 0,
                bottom: 0,
                width: 4,
                child: Container(
                    decoration: BoxDecoration(color: Palette.text, borderRadius: BorderRadius.circular(2)))),
          ]);
        }),
      ),
      const SizedBox(height: 6),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        const Text('0 m', style: TextStyle(fontSize: 11, color: Palette.muted)),
        for (final l in station.levels)
          Text('${app.s.status(l.status).split(' ').first} ${_n(l.value)}',
              style: const TextStyle(fontSize: 11, color: Palette.muted)),
        Text('${_n(max)} m', style: const TextStyle(fontSize: 11, color: Palette.muted)),
      ]),
    ]);
  }
}

String _n(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
String fmtM(double v) => '${v.toStringAsFixed(2)} m';

String ago(DateTime t) {
  final d = DateTime.now().difference(t);
  final s = app.s;
  if (d.inMinutes < 1) return s.t('agoNow');
  if (d.inMinutes < 60) return s.f('agoMin', {'n': '${d.inMinutes}'});
  if (d.inHours < 24) return s.f('agoHour', {'n': '${d.inHours}'});
  return s.f('agoDay', {'n': '${d.inDays}'});
}

class TrendLabel extends StatelessWidget {
  final double? rate;
  const TrendLabel(this.rate, {super.key});

  @override
  Widget build(BuildContext context) {
    final r = rate;
    if (r == null) return const SizedBox.shrink();
    // Below 0.05 the figure would read "0.0 m/hr", so call it steady.
    final up = r >= 0.05, down = r < -0.02;
    final color = up ? const Color(0xFFA33A00) : const Color(0xFF1E6B45);
    final text = up
        ? '${app.s.t('rising')} ${r.toStringAsFixed(1)} m/hr'
        : down
            ? app.s.t('falling')
            : app.s.t('steady');
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(up ? Icons.arrow_upward : (down ? Icons.arrow_downward : Icons.remove), size: 16, color: color),
      const SizedBox(width: 4),
      Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 14)),
    ]);
  }
}

/// Simple line chart with dashed threshold lines. No chart package needed.
class LevelChart extends StatelessWidget {
  final StationState state;
  const LevelChart(this.state, {super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'River level chart',
      child: CustomPaint(size: const Size(double.infinity, 220), painter: _ChartPainter(state)),
    );
  }
}

class _ChartPainter extends CustomPainter {
  final StationState st;
  _ChartPainter(this.st);

  @override
  void paint(Canvas canvas, Size size) {
    const left = 30.0, bottom = 20.0, top = 8.0;
    final w = size.width - left, h = size.height - bottom - top;
    final s = st.station;
    final readings = st.readings;
    var maxV = s.maxLevel;
    for (final r in readings) {
      if (r.level > maxV) maxV = r.level;
    }
    if (maxV <= 0) maxV = 1;
    double y(double v) => top + h - (v.clamp(0, maxV) / maxV) * h;

    final axis = Paint()..color = Palette.line;
    canvas.drawLine(Offset(left, top + h), Offset(size.width, top + h), axis);
    _text(canvas, '0', const Offset(0, -6) + Offset(0, top + h), Palette.muted);
    _text(canvas, '${maxV.toStringAsFixed(0)} m', Offset(0, top - 6), Palette.muted);

    for (final l in s.levels) {
      final p = Paint()
        ..color = l.status.strong
        ..strokeWidth = 1.5;
      final yy = y(l.value);
      for (var dx = left; dx < size.width; dx += 9) {
        canvas.drawLine(Offset(dx, yy), Offset((dx + 5).clamp(0, size.width).toDouble(), yy), p);
      }
      _text(canvas, '${app.s.status(l.status)} ${l.value}', Offset(size.width - 110, yy - 14), l.status.strong,
          bold: true);
    }

    if (readings.length < 2) return;
    final t0 = readings.first.time.millisecondsSinceEpoch.toDouble();
    final t1 = readings.last.time.millisecondsSinceEpoch.toDouble();
    final span = (t1 - t0) <= 0 ? 1 : (t1 - t0);
    double x(DateTime t) => left + (t.millisecondsSinceEpoch - t0) / span * w;

    final path = Path()..moveTo(x(readings.first.time), y(readings.first.level));
    for (final r in readings.skip(1)) {
      path.lineTo(x(r.time), y(r.level));
    }
    final fill = Path.from(path)
      ..lineTo(x(readings.last.time), top + h)
      ..lineTo(x(readings.first.time), top + h)
      ..close();
    canvas.drawPath(fill, Paint()..color = const Color(0xFFDCE7FA));
    canvas.drawPath(
        path,
        Paint()
          ..color = Palette.blue
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round);
    final last = Offset(x(readings.last.time), y(readings.last.level));
    canvas.drawCircle(last, 6, Paint()..color = Colors.white);
    canvas.drawCircle(last, 4.5, Paint()..color = Palette.blue);
  }

  void _text(Canvas c, String s, Offset o, Color color, {bool bold = false}) {
    final tp = TextPainter(
      text: TextSpan(
          text: s, style: TextStyle(fontSize: 10, color: color, fontWeight: bold ? FontWeight.w600 : FontWeight.w400)),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 120);
    tp.paint(c, o);
  }

  @override
  bool shouldRepaint(covariant _ChartPainter old) => old.st != st;
}
