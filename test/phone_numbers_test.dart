import 'package:flutter_test/flutter_test.dart';
import 'package:diya_alert/services/phone_numbers.dart';

void main() {
  test('clean strips spaces and punctuation', () {
    expect(PhoneNumbers.clean('077 123-4567'), '0771234567');
    expect(PhoneNumbers.clean('+94 (77) 123 4567'), '+94771234567');
  });
  test('clean rejects short or empty input', () {
    expect(PhoneNumbers.clean(''), isNull);
    expect(PhoneNumbers.clean('12345'), isNull);
    expect(PhoneNumbers.clean('abc'), isNull);
  });
  test('add ignores duplicates written differently', () {
    var l = PhoneNumbers.add([], '0771234567');
    l = PhoneNumbers.add(l, '+94 77 123 4567');
    expect(l, ['0771234567']);
    l = PhoneNumbers.add(l, '0712345678');
    expect(l.length, 2);
  });
  test('parse handles old comma text', () {
    expect(PhoneNumbers.parse('0771234567, 0712345678,'), ['0771234567', '0712345678']);
  });
}
