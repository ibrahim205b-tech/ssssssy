import 'package:flutter_test/flutter_test.dart';
import 'package:alhajji_expenses/domain/entities.dart';
import 'package:alhajji_expenses/domain/expense_summary.dart';

Expense _e(
  int id,
  String category,
  int amount,
  String day, {
  ExpenseStatus status = ExpenseStatus.active,
}) => Expense(
  id: id,
  transactionId: 'HJ-$id',
  categoryId: id,
  categoryName: category,
  title: category,
  amountIqd: amount,
  businessDate: day,
  createdAt: DateTime.utc(2026, 12, 20, 8),
  registeredBy: 1,
  registeredByName: 'المدير',
  status: status,
  isCustom: false,
);

void main() {
  group('ExpenseSummary', () {
    test('computes totals, count, average, highest and lowest', () {
      final s = ExpenseSummary.from([
        _e(1, 'غاز', 10000, '2026-12-20'),
        _e(2, 'لحم', 30000, '2026-12-20'),
        _e(3, 'دجاج', 20000, '2026-12-21'),
      ]);
      expect(s.totalIqd, 60000);
      expect(s.count, 3);
      expect(s.averageIqd, 20000);
      expect(s.highest!.amountIqd, 30000);
      expect(s.lowest!.amountIqd, 10000);
    });

    test('excludes cancelled expenses from every figure', () {
      final s = ExpenseSummary.from([
        _e(1, 'غاز', 10000, '2026-12-20'),
        _e(2, 'لحم', 90000, '2026-12-20', status: ExpenseStatus.cancelled),
      ]);
      expect(s.totalIqd, 10000);
      expect(s.count, 1);
      expect(s.breakdown.single.name, 'غاز');
    });

    test('category breakdown is sorted by total and ratios sum to one', () {
      final s = ExpenseSummary.from([
        _e(1, 'غاز', 10000, '2026-12-20'),
        _e(2, 'لحم', 30000, '2026-12-20'),
        _e(3, 'غاز', 10000, '2026-12-21'),
      ]);
      expect(s.breakdown.map((b) => b.name), ['لحم', 'غاز']);
      expect(s.breakdown.first.ratio, closeTo(0.6, 1e-9));
      expect(
        s.breakdown.fold<double>(0, (a, b) => a + b.ratio),
        closeTo(1, 1e-9),
      );
    });

    test('daily totals group by business date', () {
      final s = ExpenseSummary.from([
        _e(1, 'غاز', 10000, '2026-12-20'),
        _e(2, 'لحم', 5000, '2026-12-20'),
        _e(3, 'دجاج', 7000, '2026-12-21'),
      ]);
      expect(s.totalsByDate, {'2026-12-20': 15000, '2026-12-21': 7000});
    });

    test('empty input gives zeroed, empty summary', () {
      final s = ExpenseSummary.from(const []);
      expect(s.isEmpty, isTrue);
      expect(s.totalIqd, 0);
      expect(s.highest, isNull);
    });
  });

  group('DailyFinancials', () {
    test('estimated remaining balance is sales minus expenses', () {
      const f = DailyFinancials(salesIqd: 500000, expensesIqd: 320000);
      expect(f.estimatedRemainingIqd, 180000);
      expect(f.expenseToSalesRatio, closeTo(0.64, 1e-9));
    });

    test('expense ratio is null when sales are not recorded', () {
      const f = DailyFinancials(salesIqd: 0, expensesIqd: 1000);
      expect(f.expenseToSalesRatio, isNull);
      expect(f.estimatedRemainingIqd, -1000);
    });
  });
}
