import 'dart:convert';

import 'package:http/http.dart' as http;

import 'store.dart';

/// One official warning listed by the Disaster Management Centre.
/// Only the title, time and the link to the DMC's own PDF are kept: the app never
/// restates a warning in its own words.
class OfficialWarning {
  final String title;
  final DateTime? time;
  final String pdf;
  final String level; // colour printed on the warning, lower case ('amber'), or ''
  const OfficialWarning(this.title, this.time, this.pdf, [this.level = '']);

  factory OfficialWarning.fromJson(Map<String, dynamic> j) {
    final t = '${j['time'] ?? ''}'.padLeft(5, '0');
    final when = DateTime.tryParse('${j['date']}T${t.isEmpty || t == '00000' ? '00:00' : t}:00+05:30');
    return OfficialWarning('${j['title']}', when, '${j['pdf']}', '${j['level'] ?? ''}');
  }

  /// True when the warning's title names one of these rivers (matched on the river name).
  bool mentions(Iterable<String> rivers) {
    final t = title.toLowerCase();
    return rivers.any((r) => r.trim().length >= 4 && t.contains(r.toLowerCase().trim()));
  }

  String get id => pdf;

  /// 1 = Amber / unknown (one notification), 2 = Orange (repeats until opened),
  /// 3 = Red (repeats like a Major alarm, ignores quiet hours).
  int get rank => switch (level) { 'red' => 3, 'orange' => 2, _ => 1 };
}

class WarningsApi {
  static const url = 'https://raw.githubusercontent.com/dilshana-dasthakeer/diya-alert/main/data/warnings.json';
  static const _kCache = 'warnings_cache';

  /// Newest first. Falls back to the copy saved on the phone when offline.
  static Future<List<OfficialWarning>> load(Store store, {http.Client? client}) async {
    String? body;
    try {
      final res = await (client ?? http.Client()).get(Uri.parse(url)).timeout(const Duration(seconds: 20));
      if (res.statusCode == 200) {
        body = utf8.decode(res.bodyBytes);
        await store.p.setString(_kCache, body);
      }
    } catch (_) {}
    body ??= store.p.getString(_kCache);
    if (body == null) return const [];
    try {
      final items = (jsonDecode(body)['items'] as List? ?? const []);
      return [for (final i in items) OfficialWarning.fromJson(Map<String, dynamic>.from(i as Map))];
    } catch (_) {
      return const [];
    }
  }
}
