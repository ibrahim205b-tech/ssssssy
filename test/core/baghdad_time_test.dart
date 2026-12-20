import 'package:flutter_test/flutter_test.dart';
import 'package:alhajji_expenses/core/baghdad_time.dart';

void main() {
  group('BaghdadTime', () {
    test('uses UTC+3 for the business date', () {
      // 22:30 UTC on 20 Dec is 01:30 on 21 Dec in Baghdad.
      final utc = DateTime.utc(2026, 12, 20, 22, 30);
      expect(BaghdadTime.businessDateOf(utc), '2026-12-21');
      expect(BaghdadTime.displayTime(utc), '01:30');
    });

    test('keeps the same date before the Baghdad midnight boundary', () {
      // 20:59 UTC is 23:59 Baghdad on the same day.
      expect(
        BaghdadTime.businessDateOf(DateTime.utc(2026, 12, 20, 20, 59)),
        '2026-12-20',
      );
    });

    test('shifts keys across month and year boundaries', () {
      expect(BaghdadTime.shiftKey('2026-01-01', -1), '2025-12-31');
      expect(BaghdadTime.shiftKey('2026-02-28', 1), '2026-03-01');
      expect(BaghdadTime.shiftKey('2024-02-28', 1), '2024-02-29');
    });

    test('rangeKeys is inclusive', () {
      expect(BaghdadTime.rangeKeys('2026-12-30', '2027-01-02'), [
        '2026-12-30',
        '2026-12-31',
        '2027-01-01',
        '2027-01-02',
      ]);
      expect(BaghdadTime.rangeKeys('2026-12-20', '2026-12-20'), ['2026-12-20']);
    });

    test('formats display dates as yyyy/MM/dd', () {
      expect(BaghdadTime.displayDate('2026-12-05'), '2026/12/05');
    });
  });
}
