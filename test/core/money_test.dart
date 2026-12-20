import 'package:flutter_test/flutter_test.dart';
import 'package:alhajji_expenses/core/money.dart';

void main() {
  group('Money', () {
    test('formats IQD with grouping and currency label', () {
      expect(Money.iqd(0), '0 د.ع');
      expect(Money.iqd(1500), '1,500 د.ع');
      expect(Money.iqd(25000000), '25,000,000 د.ع');
    });

    test('parses western and arabic-indic digits, ignoring separators', () {
      expect(Money.parse('12,500'), 12500);
      expect(Money.parse('١٢٫٥٠٠'.replaceAll('٫', '')), 12500);
      expect(Money.parse(' 3 000 '), 3000);
    });

    test('returns null when there are no digits', () {
      expect(Money.parse(''), isNull);
      expect(Money.parse('abc'), isNull);
    });

    test('percent formatting', () {
      expect(Money.percent(0.345), '34.5%');
      expect(Money.percent(0), '0.0%');
    });
  });
}
