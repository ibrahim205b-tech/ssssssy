import 'package:flutter_test/flutter_test.dart';
import 'package:alhajji_expenses/core/transaction_id.dart';

void main() {
  test('transaction IDs carry the Baghdad date and are unique in practice', () {
    final now = DateTime.utc(2026, 12, 20, 22, 30); // 21 Dec in Baghdad
    final ids = List.generate(2000, (_) => TransactionId.generate(now));
    expect(ids.every((id) => id.startsWith('HJ-20261221-')), isTrue);
    expect(ids.toSet().length, greaterThan(1990));
  });

  test('IDs avoid ambiguous characters', () {
    final id = TransactionId.generate(DateTime.utc(2026, 1, 1));
    final suffix = id.split('-').last;
    expect(suffix, isNot(contains(RegExp('[01OI]'))));
  });
}
