import 'package:flutter_test/flutter_test.dart';
import 'package:alhajji_expenses/core/pin_hasher.dart';

void main() {
  group('PinHasher', () {
    test('verifies the correct PIN and rejects a wrong one', () {
      final stored = PinHasher.create('4821');
      expect(PinHasher.verify('4821', stored), isTrue);
      expect(PinHasher.verify('4822', stored), isFalse);
      expect(PinHasher.verify('', stored), isFalse);
    });

    test('never stores the PIN in plain text and salts every hash', () {
      final a = PinHasher.create('1234');
      final b = PinHasher.create('1234');
      expect(a.hash, isNot(contains('1234')));
      expect(a.salt, isNot(b.salt));
      expect(a.hash, isNot(b.hash));
    });

    test('validates PIN length and digits', () {
      expect(PinHasher.isValidPin('1234'), isTrue);
      expect(PinHasher.isValidPin('123456'), isTrue);
      expect(PinHasher.isValidPin('123'), isFalse);
      expect(PinHasher.isValidPin('1234567'), isFalse);
      expect(PinHasher.isValidPin('12a4'), isFalse);
    });
  });
}
