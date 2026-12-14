import 'package:diya_alert/l10n/place_names.dart';
import 'package:diya_alert/services/search.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  romanSearchTests();
  group('local names', () {
    test('rivers: English stays, Sinhala and Tamil get the right word for river', () {
      expect(localRiver('Mahaweli Ganga', 'en'), 'Mahaweli Ganga');
      expect(localRiver('Mahaweli Ganga', 'si'), 'මහවැලි ගඟ');
      expect(localRiver('Mahaweli Ganga', 'ta'), 'மகாவலி கங்கை');
      expect(localRiver('Attanagalu Oya', 'si'), 'අත්තනගලු ඔය');
      expect(localRiver('Attanagalu Oya', 'ta'), 'அத்தனகலு ஓயா');
    });

    test('an unknown river or place falls back to English', () {
      expect(localRiver('Nowhere Ganga', 'si'), 'Nowhere Ganga');
      expect(localPlace('Nowhere', 'ta'), 'Nowhere');
    });

    test('places: English stays, Sinhala and Tamil are used', () {
      expect(localPlace('Peradeniya', 'en'), 'Peradeniya');
      expect(localPlace('Peradeniya', 'si'), 'පේරාදෙණිය');
      expect(localPlace('Peradeniya', 'ta'), 'பேராதனை');
      expect(localPlace('Kalawellawa - Millakanda', 'si'), 'කලවැල්ල - මිල්ලකන්ද');
    });

    test('every listed place has a Sinhala and a Tamil name', () {
      kPlaceNames.forEach((k, v) {
        expect(k, k.toLowerCase(), reason: 'key must be lower case: $k');
        expect(v.length, 2, reason: k);
        expect(v.every((n) => n.trim().isNotEmpty), isTrue, reason: k);
      });
    });

    test('search finds a gauge by its Sinhala or Tamil place name', () {
      expect(gaugeMatches('Mahaweli Ganga', 'Peradeniya', 'පේරාදෙණිය'), isTrue);
      expect(gaugeMatches('Mahaweli Ganga', 'Peradeniya', 'பேராதனை'), isTrue);
      expect(gaugeMatches('Mahaweli Ganga', 'Nawalapitiya', 'පේරාදෙණිය'), isFalse);
    });
  });
}

void romanSearchTests() {
  group('English-letter (Singlish / Tanglish) search', () {
    bool m(String river, String place, String q) => gaugeMatches(river, place, q);

    test('different spellings of the same name find the same gauge', () {
      expect(m('Mahaweli Ganga', 'Peradeniya', 'mahaveli'), isTrue);
      expect(m('Mahaweli Ganga', 'Peradeniya', 'mahawali'), isTrue);
      expect(m('Kelani Ganga', 'Kithulgala', 'kitulgala'), isTrue);
      expect(m('Kalu Ganga', 'Rathnapura', 'ratnapura'), isTrue);
      expect(m('Kalu Ganga', 'Rathnapura', 'kaloo ganga'), isTrue);
      expect(m('Menik Ganga', 'Katharagama', 'kataragama'), isTrue);
      expect(m('Mahaweli Ganga', 'Weraganthota', 'veragantota'), isTrue);
      expect(m('Kirindi Oya', 'Wellawaya', 'welavaya'), isTrue);
    });

    test('vowel differences do not matter for longer words', () {
      expect(m('Kelani Ganga', 'Hanwella', 'kalani'), isTrue);
      expect(m('Nilwala Ganga', 'Panadugama', 'nilvala'), isTrue);
    });

    test('the word for river is optional once a name is typed', () {
      expect(m('Kalu Ganga', 'Rathnapura', 'kalu gaga'), isTrue);
      expect(m('Kalu Ganga', 'Rathnapura', 'kalu gangai'), isTrue);
      expect(m('Kuda Oya', 'Kuda Oya', 'kuda aru'), isTrue);
    });

    test('a name and a place together must both match', () {
      expect(m('Kalu Ganga', 'Rathnapura', 'kalu ratnapura'), isTrue);
      expect(m('Kalu Ganga', 'Rathnapura', 'kelani ratnapura'), isFalse);
    });

    test('different names are not confused', () {
      expect(m('Mahaweli Ganga', 'Peradeniya', 'kelani'), isFalse);
      expect(m('Kalu Ganga', 'Rathnapura', 'mahaveli'), isFalse);
      expect(m('Gin Ganga', 'Baddegama', 'nilwala'), isFalse);
    });

    test('"ganga" or "oya" on its own still only lists that kind of river', () {
      expect(m('Kalu Ganga', 'Rathnapura', 'ganga'), isTrue);
      expect(m('Kirindi Oya', 'Wellawaya', 'ganga'), isFalse);
      expect(m('Kirindi Oya', 'Wellawaya', 'oya'), isTrue);
    });

    test('script typed with or without joiners still matches', () {
      expect(gaugeMatches('Kelani Ganga', 'Hanwella', 'කැලණි'), isTrue);
      expect(gaugeMatches('Mahaweli Ganga', 'Peradeniya', 'මහ‍වැලි'), isTrue);
    });

    test('normRoman makes spelling variants equal', () {
      expect(normRoman('Mahaweli'), normRoman('Mahaveli'));
      expect(normRoman('Kithulgala'), normRoman('Kitulgala'));
      expect(normRoman('Wellawaya'), normRoman('Welawaya'));
      expect(normRoman('Kaloo'), normRoman('Kalu'));
    });
  });
}
