import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/painting.dart';
import 'package:share_plus/share_plus.dart';

import '../app_state.dart';
import '../l10n/strings.dart';
import '../l10n/place_names.dart';
import '../models/station.dart';

/// Draws a picture of the user's rivers (level, status and a small trend line)
/// and opens the system share sheet with it, so it can go out by WhatsApp etc.
class ShareCard {
  static const _w = 1080.0;

  static Future<void> share(List<StationState> states, S s, String text) async {
    final png = await _render(states, s);
    final file = File('${Directory.systemTemp.path}/flood-alert-${DateTime.now().millisecondsSinceEpoch}.png');
    await file.writeAsBytes(png);
    await SharePlus.instance.share(ShareParams(text: text, files: [XFile(file.path, mimeType: 'image/png')]));
  }

  static TextPainter _tp(String t, double size, Color c, {bool bold = false, double maxW = _w}) =>
      TextPainter(
        text: TextSpan(text: t, style: TextStyle(fontSize: size, color: c, fontWeight: bold ? FontWeight.w700 : FontWeight.w400)),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: maxW);

  static Future<Uint8List> _render(List<StationState> states, S s) async {
    // The picture is always light, so it uses the light stage colours even in dark mode.
    // [_draw] runs in one go, so no screen is drawn with the wrong colours meanwhile.
    final wasDark = Palette.dark;
    Palette.dark = false;
    final (ui.Picture, double) drawn;
    try {
      drawn = _draw(states, s);
    } finally {
      Palette.dark = wasDark;
    }
    final img = await drawn.$1.toImage(_w.toInt(), drawn.$2.toInt());
    final bytes = await _stablePng(img);
    img.dispose();
    return bytes;
  }

  static (ui.Picture, double) _draw(List<StationState> states, S s) {
    const rowH = 230.0, head = 170.0, foot = 110.0;
    final list = states.take(6).toList();
    final h = head + rowH * list.length + foot;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec, Rect.fromLTWH(0, 0, _w, h));
    c.drawRect(Rect.fromLTWH(0, 0, _w, h), Paint()..color = const Color(0xFFF4F7FA));
    c.drawRect(const Rect.fromLTWH(0, 0, _w, head - 20), Paint()..color = const Color(0xFF0277BD));
    _tp(s.t('appName'), 64, const Color(0xFFFFFFFF), bold: true, maxW: _w - 80).paint(c, const Offset(40, 36));
    _tp(s.t('statusText').replaceAll(RegExp(r'[:：]\s*$'), ''), 34, const Color(0xFFC9D6E8), maxW: _w - 80)
        .paint(c, const Offset(40, 108));

    for (var i = 0; i < list.length; i++) {
      final st = list[i];
      final y = head + i * rowH;
      final r = RRect.fromRectAndRadius(Rect.fromLTWH(30, y, _w - 60, rowH - 24), const Radius.circular(28));
      c.drawRRect(r, Paint()..color = const Color(0xFFFFFFFF));
      c.drawRRect(
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = st.status == FloodStatus.normal ? 2 : 5
            ..color = st.status == FloodStatus.normal ? const Color(0xFFD9E1EA) : st.status.strong);
      _tp(st.station.riverL, 42, const Color(0xFF0F1B2A), bold: true, maxW: 560).paint(c, Offset(64, y + 28));
      _tp(st.station.placeL, 30, const Color(0xFF5B6672), maxW: 560).paint(c, Offset(64, y + 82));
      // status pill
      final pill = _tp(s.status(st.status), 30, st.status.ink, bold: true, maxW: 300);
      final pr = RRect.fromRectAndRadius(
          Rect.fromLTWH(64, y + 134, pill.width + 40, 50), const Radius.circular(25));
      c.drawRRect(pr, Paint()..color = st.status.chip);
      pill.paint(c, Offset(84, y + 144));
      // level
      final lv = st.level == null ? '—' : '${st.level!.toStringAsFixed(2)} m';
      final lvp = _tp(lv, 64, const Color(0xFF0F1B2A), bold: true, maxW: 300);
      lvp.paint(c, Offset(_w - 64 - lvp.width, y + 24));
      // trend line
      final rd = st.readings;
      if (rd.length >= 2) {
        final lo = rd.map((e) => e.level).reduce((a, b) => a < b ? a : b);
        final hi = rd.map((e) => e.level).reduce((a, b) => a > b ? a : b);
        final span = (hi - lo).abs() < 0.05 ? 0.05 : hi - lo;
        const x0 = 640.0, x1 = _w - 64, y0 = 130.0, y1 = 190.0;
        final path = Path();
        for (var k = 0; k < rd.length; k++) {
          final x = x0 + (x1 - x0) * k / (rd.length - 1);
          final yy = y + y1 - (y1 - y0) * (rd[k].level - lo) / span;
          k == 0 ? path.moveTo(x, yy) : path.lineTo(x, yy);
        }
        c.drawPath(
            path,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 6
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round
              ..color = st.status.strong);
      }
    }
    _tp(s.t('appName') + ' · Sri Lanka', 32, const Color(0xFF5B6672), bold: true, maxW: _w - 80)
        .paint(c, Offset(40, h - 80));
    return (rec.endRecording(), h);
  }

  /// Some Android phones hand back a half-drawn, scrambled picture on the first
  /// read (flutter/flutter#196627). Read until two reads in a row match.
  static Future<Uint8List> _stablePng(ui.Image img) async {
    Future<Uint8List> read() async =>
        (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    var last = await read();
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final next = await read();
      if (listEquals(last, next)) return next;
      last = next;
    }
    return last;
  }
}
