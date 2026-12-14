import '../app_state.dart';
import '../models/station.dart';
import '../services/search.dart';

/// Sinhala and Tamil names for the gauge places in the DMC bulletin, which is
/// English only. Key: the English place, lower case. Value: [Sinhala, Tamil].
/// A place that is not listed is shown in English, so a new gauge never breaks.
/// Needs a check by a native speaker before release.
const Map<String, List<String>> kPlaceNames = {
  'nagalagam street': ['නාගලගම් වීදිය', 'நாகலகம் வீதி'],
  'hanwella': ['හංවැල්ල', 'ஹன்வெல்ல'],
  'glencourse': ['ග්ලෙන්කෝස්', 'கிளென்கோர்ஸ்'],
  'kithulgala': ['කිතුල්ගල', 'கித்துல்கல'],
  'holombuwa': ['හොලොම්බුව', 'ஹொலொம்புவ'],
  'deraniyagala': ['දෙරණියගල', 'தெரணியகல'],
  'norwood': ['නෝර්වුඩ්', 'நோர்வுட்'],
  'putupaula': ['පුටුපාල', 'புதுபௌல'],
  'ellagawa': ['ඇල්ලගාව', 'எல்லகாவ'],
  'rathnapura': ['රත්නපුර', 'இரத்தினபுரி'],
  'ratnapura': ['රත්නපුර', 'இரத்தினபுரி'],
  'magura': ['මගුර', 'மகுர'],
  'kalawellawa - millakanda': ['කලවැල්ල - මිල්ලකන්ද', 'களவெல்லாவ - மில்லகந்த'],
  'baddegama': ['බද්දේගම', 'பத்தேகம'],
  'thawalama': ['තවලම', 'தவலம'],
  'thalgahagoda': ['තල්ගහගොඩ', 'தல்கஹகொட'],
  'panadugama': ['පානදුගම', 'பாணதுகம'],
  'pitabeddara': ['පිටබැද්දර', 'பிட்டபெத்தர'],
  'urawa': ['උරාව', 'ஊராவ'],
  'moraketiya': ['මොරකැටිය', 'மொரகெட்டிய'],
  'thanamalwila': ['තණමල්විල', 'தணமல்வில'],
  'wellawaya': ['වැල්ලවාය', 'வெல்லவாய'],
  'kuda oya': ['කුඩා ඔය', 'குடா ஓயா'],
  'katharagama': ['කතරගම', 'கதிர்காமம்'],
  'nakkala': ['නක්කල', 'நக்கல'],
  'siyambalanduwa': ['සියඹලාණ්ඩුව', 'சியம்பலாண்டுவ'],
  'padiyathalawa': ['පදියතලාව', 'படியத்தலாவ'],
  'manampitiya': ['මනම්පිටිය', 'மனம்பிட்டிய'],
  'weraganthota': ['වෙරගන්තොට', 'வெரகந்தொட'],
  'peradeniya': ['පේරාදෙණිය', 'பேராதனை'],
  'nawalapitiya': ['නාවලපිටිය', 'நாவலப்பிட்டி'],
  'thaldena': ['තල්දෙන', 'தல்தென'],
  'horowpothana': ['හොරොව්පතාන', 'ஹொரவ்பொத்தான'],
  'yaka wewa': ['යක වැව', 'யக வெவ'],
  'thanthirimale': ['තන්තිරිමලේ', 'தந்திரிமலை'],
  'galgamuwa': ['ගල්ගමුව', 'கல்கமுவ'],
  'moragaswewa': ['මොරගස්වැව', 'மொரகஸ்வெவ'],
  'badalgama': ['බඩල්ගම', 'படல்கம'],
  'giriulla': ['ගිරිඋල්ල', 'கிரியுல்ல'],
  'dunamale': ['දුනමලේ', 'துனமலே'],
};

int _idx(String lang) => lang == 'si' ? 0 : 1;

/// "Mahaweli Ganga" -> "මහවැලි ගඟ" / "மகாவலி கங்கை"; English (or unknown) stays as it is.
String localRiver(String river, String lang) {
  if (lang != 'si' && lang != 'ta') return river;
  final names = kRiverAliases[riverCore(river)];
  if (names == null) return river;
  final isOya = RegExp(r'\boya\b', caseSensitive: false).hasMatch(river);
  final word = lang == 'si' ? (isOya ? 'ඔය' : 'ගඟ') : (isOya ? 'ஓயா' : 'கங்கை');
  return '${names[_idx(lang)]} $word';
}

/// "Peradeniya" -> "පේරාදෙණිය" / "பேராதனை"; English (or unknown) stays as it is.
String localPlace(String place, String lang) {
  if (lang != 'si' && lang != 'ta') return place;
  final names = kPlaceNames[place.trim().toLowerCase()];
  return names == null ? place : names[_idx(lang)];
}

/// True when a Sinhala or Tamil [query] (trimmed, lower case) matches this place.
bool placeAliasMatches(String place, String query) {
  final names = kPlaceNames[place.trim().toLowerCase()];
  return names != null && names.any((n) => n.startsWith(query));
}

/// Names as shown on screen, in the person's language.
extension StationNames on Station {
  String get riverL => localRiver(river, app.s.lang);
  String get placeL => localPlace(place, app.s.lang);
}
