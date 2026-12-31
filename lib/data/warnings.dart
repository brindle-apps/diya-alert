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

  /// Those of [rivers] (names or region keys, such as "mahaweli_ganga") that the title names.
  /// The DMC writes "Mahaweli River" in warnings but "Mahaweli Ganga" in bulletins, so only the
  /// name itself has to match. "Kuda Oya" still does not match a warning for "Kuda Ganga".
  Iterable<String> riversNamed(Iterable<String> rivers) {
    final t = _plain(title);
    return rivers.where((r) {
      final m = RegExp(r'^(.+?)(?: (ganga|oya))?$').firstMatch(_plain(r));
      if (m == null) return false;
      final kind = m[2], other = kind == 'ganga' ? 'oya' : 'ganga';
      return RegExp('\\b${m[1]}(?: ?$kind\\b|\\b${kind == null ? '' : '(?! ?$other\\b)'})').hasMatch(t);
    });
  }

  bool mentions(Iterable<String> rivers) => riversNamed(rivers).isNotEmpty;

  /// Lower case, letters only, one spelling for "Mahaweli" (the DMC also writes "Mahawali").
  static String _plain(String s) =>
      s.toLowerCase().replaceAll(RegExp('[^a-z]+'), ' ').trim().replaceAll(RegExp(r'\bmaha[wv][ae]li'), 'mahaweli');

  /// The DMC lists the end of a warning as another entry: "Withdrawal - Flood Warning for ...".
  bool get ended => title.toLowerCase().startsWith('withdrawal');

  String get id => pdf;

  /// 1 = Amber / unknown (one notification), 2 = Orange (repeats until opened),
  /// 3 = Red (repeats like a Major alarm, ignores quiet hours).
  int get rank => switch (level) { 'red' => 3, 'orange' => 2, _ => 1 };
}

class WarningsApi {
  static const url = 'https://raw.githubusercontent.com/brindle-apps/diya-alert/main/data/warnings.json';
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
