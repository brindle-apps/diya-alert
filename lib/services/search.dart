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

/// True when [query] (already trimmed and lower-cased) matches this gauge.
bool gaugeMatches(String river, String place, String query) {
  if (query.isEmpty) return true;
  if ('$river $place'.toLowerCase().contains(query)) return true;
  final core = query
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty && !kRiverWords.contains(w))
      .join('');
  if (core.isEmpty) return false;
  final names = kRiverAliases[riverCore(river)];
  if (names != null && names.any((n) => n.startsWith(core))) return true;
  return placeAliasMatches(place, query);
}
