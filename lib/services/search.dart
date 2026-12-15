/// Search for the gauge list: English names plus Sinhala and Tamil river names.
///
/// River and place names in the data are English only, so a query typed in
/// Sinhala or Tamil would never match. These aliases are used only for matching;
/// what is shown on screen is unchanged. A wrong alias can only fail to match.
library;

import '../l10n/place_names.dart';

/// English river core name (lower case, without "ganga" / "oya") ->
/// Sinhala and Tamil core names (without the word for "river").
const Map<String, List<String>> kRiverAliases = {
  'kelani': ['කැලණි', 'களனி'],
  'gurugoda': ['ගුරුගොඩ', 'குருகொட'],
  'seethawaka': ['සීතාවක', 'சீதாவக்க'],
  'kehelgamu': ['කෙහෙල්ගමු', 'கெஹெல்கமு'],
  'kalu': ['කළු', 'களு'],
  'maguru': ['මගුරු', 'மகுரு'],
  'kuda': ['කුඩා', 'குடா'],
  'gin': ['ගිං', 'ஜின்'],
  'nilwala': ['නිල්වලා', 'நில்வலா'],
  'urubokka': ['උරුබොක්ක', 'உருபொக்க'],
  'walawe': ['වලවේ', 'வளவை'],
  'kirindi': ['කිරින්ද', 'கிரிந்தி'],
  'menik': ['මැණික්', 'மெனிக்'],
  'kumbukkan': ['කුඹුක්කන්', 'கும்புக்கன்'],
  'heda': ['හේඩ', 'ஹெட'],
  'maduru': ['මදුරු', 'மதுரு'],
  'mahaweli': ['මහවැලි', 'மகாவலி'],
  'badulu': ['බදුලු', 'பதுளு'],
  'yan': ['යාන්', 'யான்'],
  'mukunu': ['මුකුණු', 'முகுணு'],
  'malwathu': ['මල්වතු', 'மல்வத்து'],
  'mee': ['මී', 'மீ'],
  'deduru': ['දැදුරු', 'தெதுரு'],
  'maha': ['මහ', 'மஹா'],
  'attanagalu': ['අත්තනගලු', 'அத்தனகலு'],
};

/// Words that only mean "river" (spelling variants included). They are dropped
/// from the query so "මහවැලි ගඟ", "මහවැලි ගග" and "මහවැලි" all find the same river.
const Set<String> kRiverWords = {
  'ගඟ', 'ගග', 'ගඟේ', 'ගංගා', 'ගංගාව', 'ඔය', 'ඔයේ',
  'ஆறு', 'ஆற்று', 'கங்கை', 'ஓயா', 'ஓயாவ',
};

/// "Kelani Ganga" -> "kelani", "Kirindi Oya" -> "kirindi".
String riverCore(String river) => river
    .toLowerCase()
    .replaceAll(RegExp(r'\b(ganga|oya|river)\b'), '')
    .trim();

/// Words that only mean "river" in English letters (Sinhala and Tamil spellings).
/// They are optional in a search: "kalu gaga" finds Kalu Ganga.
const Set<String> kRomanRiverWords = {
  'ganga', 'gange', 'gaga', 'ganka', 'gangai', 'kangai', 'oya', 'oyaa', 'oiya',
  'aru', 'aaru', 'ar', 'ela', 'river', 'ge',
};

/// English-letter spelling made forgiving, so the many ways people write the same
/// Sinhala or Tamil name end up equal: Mahaweli / Mahaveli, Kithulgala / Kitulgala,
/// Rathnapura / Ratnapura, Kaloo / Kalu, Wellawaya / Welavaya.
String normRoman(String s) {
  var t = s.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
  const swaps = [
    ['kh', 'k'], ['gh', 'g'], ['bh', 'b'], ['dh', 'd'], ['th', 't'], ['ph', 'p'],
    ['sh', 's'], ['w', 'v'], ['z', 's'], ['q', 'k'], ['x', 'ks'],
    ['oo', 'u'], ['ee', 'i'], ['aa', 'a'], ['ii', 'i'], ['uu', 'u'], ['ou', 'u'],
  ];
  for (final p in swaps) {
    t = t.replaceAll(p[0], p[1]);
  }
  // Doubled letters count once: Wellawaya == Welawaya.
  return t.replaceAllMapped(RegExp(r'(.)\1+'), (m) => m[1]!);
}

/// The same with the vowels taken out, for the vowels people disagree on
/// (Kelani / Kalani, Mahaweli / Mahawali).
String _skeleton(String normalised) => normalised.replaceAll(RegExp(r'[aeiou]'), '');

bool _hasScript(String s) => RegExp(r'[^\x00-\x7F]').hasMatch(s);

String _stripJoiners(String s) => s.replaceAll('\u200d', '').replaceAll('\u200c', '');

/// True when [query] (already trimmed and lower-cased) matches this gauge.
///
/// Understands English names, Sinhala and Tamil script, and Sinhala or Tamil written
/// in English letters ("Singlish") with any reasonable spelling.
bool gaugeMatches(String river, String place, String query) {
  if (query.isEmpty) return true;
  final english = '$river $place'.toLowerCase();
  if (english.contains(query)) return true;
  return _hasScript(query)
      ? _scriptMatches(river, place, _stripJoiners(query))
      : _romanMatches(river, place, query);
}

bool _scriptMatches(String river, String place, String query) {
  final core = query
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty && !kRiverWords.contains(w))
      .join('');
  if (core.isEmpty) {
    // Only "river" was typed (ගඟ, ගංගා, ඔය, ஆறு ...): list every river of that kind.
    final words = query.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    if (words.isEmpty) return false;
    final r = river.toLowerCase();
    return words.any((w) {
      if (w == 'ඔය' || w == 'ඔයේ' || w == 'ஓயா' || w == 'ஓயாவ') return r.contains('oya');
      if (w == 'ஆறு' || w == 'ஆற்று') return true;
      return r.contains('ganga');
    });
  }
  final names = kRiverAliases[riverCore(river)];
  if (names != null && names.any((n) => _stripJoiners(n).startsWith(core))) return true;
  return placeAliasMatches(place, core);
}

bool _romanMatches(String river, String place, String query) {
  final tokens = query.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  final target = normRoman('$river $place');
  final targetSkeleton = _skeleton(target);

  bool tokenMatches(String w) {
    final n = normRoman(w);
    if (n.isEmpty) return false;
    if (target.contains(n)) return true;
    final k = _skeleton(n);
    return k.length >= 3 && targetSkeleton.contains(k);
  }

  final hasName = tokens.any((w) => !kRomanRiverWords.contains(w));
  for (final w in tokens) {
    if (tokenMatches(w)) continue;
    // "Gaga", "oya" and the like are optional once a name has been typed.
    if (hasName && kRomanRiverWords.contains(w)) continue;
    return false;
  }
  return tokens.isNotEmpty;
}
