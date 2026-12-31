import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models/station.dart';
import '../theme.dart';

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
          style: TextStyle(color: status.onChip, fontWeight: FontWeight.w700, fontSize: large ? 14 : 13)),
    );
  }
}

/// White rounded panel used for every group of content.
/// A real [Material], so rows inside it show their tap ripple.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? border;
  final double borderWidth;
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.border,
    this.borderWidth = 1,
  });

  @override
  Widget build(BuildContext context) => Material(
        color: Palette.card,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Dim.card),
          side: BorderSide(color: border ?? Palette.line, width: borderWidth),
        ),
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      );
}

/// Large title at the top of each tab.
class PageTitle extends StatelessWidget {
  final String text;
  const PageTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) =>
      // Shrinks rather than cutting off: Sinhala and Tamil titles are long.
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Text(text, maxLines: 1, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
      );
}

/// A short label in a narrow column: one word per line, shrunk if a word is too wide, so
/// long Sinhala and Tamil words are never broken in the middle.
class NarrowLabel extends StatelessWidget {
  final String text;
  final TextStyle style;
  final bool center;
  const NarrowLabel(this.text, {super.key, required this.style, this.center = false});

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: center ? Alignment.topCenter : Alignment.topLeft,
        child: Text(text.replaceAll(' ', '\n'),
            textAlign: center ? TextAlign.center : TextAlign.start, style: style),
      );
}

/// Heading above a group of cards.
class SectionTitle extends StatelessWidget {
  final String text;
  final String? sub;
  const SectionTitle(this.text, {super.key, this.sub});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(
            header: true,
            child: Text(text, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Palette.text)),
          ),
          if (sub != null) ...[
            const SizedBox(height: 4),
            Text(sub!, style: TextStyle(fontSize: 13, height: 1.4, color: Palette.muted)),
          ],
        ]),
      );
}

/// Icon on a soft square, used at the start of rows.
class IconBadge extends StatelessWidget {
  final IconData icon;
  final Color? color;
  final Color? background;
  const IconBadge(this.icon, {super.key, this.color, this.background});

  @override
  Widget build(BuildContext context) => Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(color: background ?? Palette.tint, borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, size: 22, color: color ?? Palette.blue),
      );
}

/// A river level in large figures. Never wraps between the number and its unit.
class LevelText extends StatelessWidget {
  final double? level;
  final double size;
  final Color? color;
  const LevelText(this.level, {super.key, this.size = 36, this.color});

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          level == null ? '—' : fmtM(level!),
          maxLines: 1,
          style: TextStyle(
            fontSize: size,
            height: 1.15,
            fontWeight: FontWeight.w800,
            color: color ?? Palette.text,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      );
}

/// One block per stage with a marker for the current level. The blocks are the same width, so
/// each stage's name and starting height always fit under it; the marker moves within a block
/// in proportion to how far the water is between that stage and the next.
class LevelBar extends StatelessWidget {
  final Station station;
  final double level;
  const LevelBar({super.key, required this.station, required this.level});

  /// Where the marker sits, from 0 (dry) to 1 (top of the bar).
  static double position(Station station, double level) {
    final stops = [0.0, ...station.levels.map((l) => l.value)];
    var i = 0;
    while (i + 1 < stops.length && level >= stops[i + 1]) {
      i++;
    }
    final from = stops[i];
    final to = i + 1 < stops.length ? stops[i + 1] : (station.maxLevel > from ? station.maxLevel : from + 1);
    final within = to <= from ? 0.0 : ((level - from) / (to - from)).clamp(0.0, 1.0);
    return (i + within) / stops.length;
  }

  @override
  Widget build(BuildContext context) {
    final now = station.statusFor(level);
    final stops = <(double, FloodStatus)>[(0.0, FloodStatus.normal), ...station.levels.map((l) => (l.value, l.status))];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: 24,
        child: LayoutBuilder(builder: (context, c) {
          final x = (c.maxWidth * position(station, level) - 3).clamp(0.0, c.maxWidth - 6);
          return Stack(children: [
            Positioned.fill(
              top: 6,
              bottom: 6,
              child: Row(children: [
                for (var i = 0; i < stops.length; i++) ...[
                  if (i > 0) const SizedBox(width: 3),
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        // The current stage is solid, the others pale.
                        color: stops[i].$2.strong.withValues(alpha: stops[i].$2 == now ? 1 : (Palette.dark ? 0.4 : 0.3)),
                        borderRadius: BorderRadius.horizontal(
                          left: Radius.circular(i == 0 ? 6 : 2),
                          right: Radius.circular(i == stops.length - 1 ? 6 : 2),
                        ),
                      ),
                    ),
                  ),
                ],
              ]),
            ),
            Positioned(
              left: x,
              top: 0,
              bottom: 0,
              width: 6,
              child: Container(
                decoration: BoxDecoration(
                  color: Palette.text,
                  borderRadius: BorderRadius.circular(3),
                  border: Border.all(color: Palette.card, width: 1),
                ),
              ),
            ),
          ]);
        }),
      ),
      const SizedBox(height: 4),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < stops.length; i++) ...[
          if (i > 0) const SizedBox(width: 3),
          Expanded(
            child: NarrowLabel(
              // Joined with a no-break space so the figure and unit share a line.
              '${_n(stops[i].$1)}\u00A0m ${app.s.status(stops[i].$2)}',
              style: TextStyle(
                fontSize: 12,
                height: 1.3,
                color: stops[i].$2 == now ? Palette.text : Palette.muted,
                fontWeight: stops[i].$2 == now ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
        ],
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
    final color = up ? FloodStatus.minor.ink : FloodStatus.normal.ink;
    final text = up
        ? '${app.s.t('rising')} ${r.toStringAsFixed(1)} m/hr'
        : down
            ? app.s.t('falling')
            : app.s.t('steady');
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(up ? Icons.arrow_upward : (down ? Icons.arrow_downward : Icons.remove), size: 16, color: color),
      const SizedBox(width: 4),
      Flexible(child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 14))),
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
      child: CustomPaint(
        size: const Size(double.infinity, 260),
        painter: _ChartPainter(state, app.s.lang, Palette.dark, DefaultTextStyle.of(context).style),
      ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  final StationState st;
  final String lang;
  final bool dark;
  final TextStyle base; // the app's own font, so Sinhala and Tamil labels draw correctly
  _ChartPainter(this.st, this.lang, this.dark, this.base);

  @override
  void paint(Canvas canvas, Size size) {
    const left = 38.0, bottom = 24.0, top = 18.0;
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
    _text(canvas, '0 m', Offset(0, top + h - 7), Palette.muted);

    // Water first, so the level lines and their names stay readable on top of it.
    Offset? last;
    if (readings.length >= 2) {
      final t0 = readings.first.time.millisecondsSinceEpoch.toDouble();
      final t1 = readings.last.time.millisecondsSinceEpoch.toDouble();
      final span = (t1 - t0) <= 0 ? 1 : (t1 - t0);
      // Stop short of the edge so the last dot is not cut off.
      double x(DateTime t) => left + (t.millisecondsSinceEpoch - t0) / span * (w - 7);

      final path = Path()..moveTo(x(readings.first.time), y(readings.first.level));
      for (final r in readings.skip(1)) {
        path.lineTo(x(r.time), y(r.level));
      }
      last = Offset(x(readings.last.time), y(readings.last.level));
      final fill = Path.from(path)
        ..lineTo(last.dx, top + h)
        ..lineTo(left, top + h)
        ..close();
      canvas.drawPath(fill, Paint()..color = Palette.chartFill);
      canvas.drawPath(
          path,
          Paint()
            ..color = Palette.blue
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..strokeJoin = StrokeJoin.round);
      _text(canvas, _clock(readings.first.time), Offset(left, top + h + 6), Palette.muted);
      _text(canvas, _clock(readings.last.time), Offset(size.width, top + h + 6), Palette.muted, alignRight: true);
    }

    // Names sit above their line. When two levels are close, the upper name moves up to stay clear.
    var floor = double.infinity;
    for (final l in s.levels) {
      final p = Paint()
        ..color = l.status.strong
        ..strokeWidth = 1.5;
      final yy = y(l.value);
      for (var dx = left; dx < size.width; dx += 9) {
        canvas.drawLine(Offset(dx, yy), Offset((dx + 5).clamp(0, size.width).toDouble(), yy), p);
      }
      var ty = yy - 16;
      if (ty > floor - 15) ty = floor - 15;
      floor = ty;
      _text(canvas, app.s.status(l.status), Offset(left + 6, ty), l.status.ink, bold: true, backed: true);
      _text(canvas, '${_n(l.value)} m', Offset(0, ty + 8), l.status.ink, bold: true);
    }

    if (last != null) {
      canvas.drawCircle(last, 7, Paint()..color = Palette.card);
      canvas.drawCircle(last, 5, Paint()..color = Palette.blue);
    }
  }

  /// Sri Lanka time, whatever the phone is set to.
  static String _clock(DateTime t) {
    final l = t.toUtc().add(const Duration(hours: 5, minutes: 30));
    final h = l.hour % 12 == 0 ? 12 : l.hour % 12;
    return '$h:${l.minute.toString().padLeft(2, '0')} ${l.hour < 12 ? 'AM' : 'PM'}';
  }

  void _text(Canvas c, String s, Offset o, Color color, {bool bold = false, bool alignRight = false, bool backed = false}) {
    final tp = TextPainter(
      text: TextSpan(
          text: s,
          style: base.copyWith(
              fontSize: 11, height: 1.2, color: color, fontWeight: bold ? FontWeight.w700 : FontWeight.w400)),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: 200);
    if (backed) {
      c.drawRect((o & tp.size).inflate(1), Paint()..color = Palette.card.withValues(alpha: 0.85));
    }
    tp.paint(c, alignRight ? o - Offset(tp.width, 0) : o);
    tp.dispose();
  }

  @override
  bool shouldRepaint(covariant _ChartPainter old) =>
      old.st != st || old.lang != lang || old.dark != dark || old.base != base;
}
