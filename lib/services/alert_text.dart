import '../l10n/strings.dart';
import '../models/station.dart';

/// Text of a flood notification. What to do comes first, because a folded notification and many
/// lock screens show only the first line. Then the level, what comes next, and how old the reading is.
String floodBody(StationState st, S s, {DateTime? now}) {
  final reading = st.latest!;
  final clock = now ?? DateTime.now();
  final rate = st.ratePerHour;
  final rising = rate != null && rate > 0.02;
  final next = st.station.nextAbove(reading.level);
  final hours = st.hoursToNext();
  final age = clock.difference(reading.time).inMinutes / 60;
  final lines = [
    s.action(st.status),
    '${reading.level.toStringAsFixed(2)} m.${rising ? ' ${s.t('rising')} ${rate.toStringAsFixed(1)} m/hr.' : ''}',
    // The estimate counts from the reading, so take off the time since. Too far ahead, or from a
    // reading too old, it would be a guess.
    if (rising && next != null && hours != null && hours <= 24 && age <= 6)
      s.f('reachIn', {
        's': s.status(next.status),
        'v': '${next.value}',
        'h': '${(hours - age).ceil().clamp(1, 24)}',
      }),
    '${s.t('updated')} ${readingTime(reading.time, clock)}',
  ];
  return lines.join('\n');
}

/// The one line under the title when the alert is opened out to its colour picture. The picture already
/// says what to do and a phone may cut this line, so the reading goes first here.
String pictureLine(String body) {
  final lines = body.split('\n');
  return [...lines.skip(1), lines.first].join(' ');
}

/// "09:00" in Sri Lanka time, with the date in front when it is not today's reading.
String readingTime(DateTime t, DateTime now) {
  DateTime lk(DateTime d) => d.toUtc().add(const Duration(hours: 5, minutes: 30));
  String two(int n) => n.toString().padLeft(2, '0');
  final a = lk(t), b = lk(now);
  final today = a.year == b.year && a.month == b.month && a.day == b.day;
  return '${today ? '' : '${a.year}-${two(a.month)}-${two(a.day)} '}${two(a.hour)}:${two(a.minute)}';
}
