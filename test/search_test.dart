import 'package:flutter_test/flutter_test.dart';
import 'package:diya_alert/services/search.dart';

void main() {
  group('gaugeMatches', () {
    test('English still matches river and place, any case', () {
      expect(gaugeMatches('Mahaweli Ganga', 'Peradeniya', 'perad'), isTrue);
      expect(gaugeMatches('Mahaweli Ganga', 'Peradeniya', 'mahaweli'), isTrue);
      expect(gaugeMatches('Mahaweli Ganga', 'Peradeniya', 'kelani'), isFalse);
    });

    test('Sinhala name with any spelling of "river" finds Mahaweli', () {
      for (final q in ['මහවැලි', 'මහවැලි ගඟ', 'මහවැලි ගග', 'මහවැලි ගංගා']) {
        expect(gaugeMatches('Mahaweli Ganga', 'Peradeniya', q), isTrue, reason: q);
      }
    });

    test('Sinhala query does not match a different river', () {
      expect(gaugeMatches('Kelani Ganga', 'Hanwella', 'මහවැලි ගග'), isFalse);
      expect(gaugeMatches('Maha Oya', 'Giriulla', 'මහවැලි'), isFalse);
    });

    test('a short Sinhala prefix matches rivers that start with it', () {
      expect(gaugeMatches('Maha Oya', 'Giriulla', 'මහ'), isTrue);
      expect(gaugeMatches('Mahaweli Ganga', 'Peradeniya', 'මහ'), isTrue);
    });

    test('Tamil names work, with and without the word for river', () {
      expect(gaugeMatches('Mahaweli Ganga', 'Peradeniya', 'மகாவலி'), isTrue);
      expect(gaugeMatches('Mahaweli Ganga', 'Peradeniya', 'மகாவலி ஆறு'), isTrue);
      expect(gaugeMatches('Kelani Ganga', 'Hanwella', 'களனி கங்கை'), isTrue);
    });

    test('only the word for river lists the rivers of that kind', () {
      expect(gaugeMatches('Kelani Ganga', 'Hanwella', 'ගඟ'), isTrue);
      expect(gaugeMatches('Kelani Ganga', 'Hanwella', 'ගංගා'), isTrue);
      expect(gaugeMatches('Kirindi Oya', 'Wellawaya', 'ගඟ'), isFalse);
      expect(gaugeMatches('Kirindi Oya', 'Wellawaya', 'ඔය'), isTrue);
      expect(gaugeMatches('Kelani Ganga', 'Hanwella', 'ඔය'), isFalse);
      expect(gaugeMatches('Kirindi Oya', 'Wellawaya', 'ஆறு'), isTrue);
    });

    test('empty query matches everything', () {
      expect(gaugeMatches('Kelani Ganga', 'Hanwella', ''), isTrue);
    });

    test('every river in the aliases has two non-empty names', () {
      kRiverAliases.forEach((k, v) {
        expect(v.length, 2, reason: k);
        expect(v.every((n) => n.isNotEmpty), isTrue, reason: k);
      });
    });

    test('riverCore strips the generic word', () {
      expect(riverCore('Kelani Ganga'), 'kelani');
      expect(riverCore('Kirindi Oya'), 'kirindi');
    });
  });
}
