/// Cleans and compares the family phone numbers the person saves.
class PhoneNumbers {
  /// Keeps digits and a leading "+", drops spaces, dashes and brackets.
  /// Returns null when it is not a usable number (fewer than 7 digits).
  static String? clean(String raw) {
    final t = raw.trim();
    if (t.isEmpty) return null;
    final plus = t.startsWith('+');
    final digits = t.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 7 || digits.length > 15) return null;
    return plus ? '+$digits' : digits;
  }

  /// The last 9 digits, so 0771234567 and +94771234567 count as the same person.
  static String _key(String n) {
    final d = n.replaceAll(RegExp(r'[^0-9]'), '');
    return d.length > 9 ? d.substring(d.length - 9) : d;
  }

  static bool same(String a, String b) => _key(a) == _key(b);

  /// Adds [raw] to [list]. Returns the new list, or the same list when the number
  /// is unusable or already saved.
  static List<String> add(List<String> list, String raw) {
    final n = clean(raw);
    if (n == null || list.any((e) => same(e, n))) return list;
    return [...list, n];
  }

  /// Splits old comma-separated text into cleaned numbers (for numbers saved before the list view).
  static List<String> parse(String text) {
    var out = <String>[];
    for (final part in text.split(RegExp(r'[,;\n]'))) {
      out = add(out, part);
    }
    return out;
  }
}
