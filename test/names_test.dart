import 'package:diya_alert/l10n/place_names.dart';
import 'package:diya_alert/services/search.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
