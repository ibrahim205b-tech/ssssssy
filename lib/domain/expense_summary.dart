import 'entities.dart';

class CategoryBreakdown {
  const CategoryBreakdown({
    required this.name,
    required this.totalIqd,
    required this.count,
    required this.ratio,
  });
  final String name;
  final int totalIqd;
  final int count;
  final double ratio; // share of the period total, 0..1
}

/// Aggregates for a set of expenses. Cancelled expenses are excluded automatically.
class ExpenseSummary {
  const ExpenseSummary({
    required this.totalIqd,
    required this.count,
    required this.averageIqd,
    required this.highest,
    required this.lowest,
    required this.breakdown,
    required this.totalsByDate,
  });

  final int totalIqd;
  final int count;
  final int averageIqd;
  final Expense? highest;
  final Expense? lowest;
  final List<CategoryBreakdown> breakdown;
  final Map<String, int> totalsByDate;

  bool get isEmpty => count == 0;

  factory ExpenseSummary.from(Iterable<Expense> expenses) {
    final active = expenses.where((e) => e.isActive).toList();
    if (active.isEmpty) {
      return const ExpenseSummary(
        totalIqd: 0,
        count: 0,
        averageIqd: 0,
        highest: null,
        lowest: null,
        breakdown: [],
        totalsByDate: {},
      );
    }

    var total = 0;
    var highest = active.first;
    var lowest = active.first;
    final byCategory = <String, ({int total, int count})>{};
    final byDate = <String, int>{};

    for (final e in active) {
      total += e.amountIqd;
      if (e.amountIqd > highest.amountIqd) highest = e;
      if (e.amountIqd < lowest.amountIqd) lowest = e;
      final name = e.categoryName ?? 'صرفيات أخرى';
      final current = byCategory[name];
      byCategory[name] = (
        total: (current?.total ?? 0) + e.amountIqd,
        count: (current?.count ?? 0) + 1,
      );
      byDate[e.businessDate] = (byDate[e.businessDate] ?? 0) + e.amountIqd;
    }

    final breakdown =
        byCategory.entries
            .map(
              (entry) => CategoryBreakdown(
                name: entry.key,
                totalIqd: entry.value.total,
                count: entry.value.count,
                ratio: total == 0 ? 0 : entry.value.total / total,
              ),
            )
            .toList()
          ..sort((a, b) => b.totalIqd.compareTo(a.totalIqd));

    return ExpenseSummary(
      totalIqd: total,
      count: active.length,
      averageIqd: (total / active.length).round(),
      highest: highest,
      lowest: lowest,
      breakdown: breakdown,
      totalsByDate: byDate,
    );
  }
}

/// Estimated remaining balance = sales - expenses. This is an ESTIMATE,
/// not verified net profit (cost of goods, salaries, rent and so on are not included).
class DailyFinancials {
  const DailyFinancials({required this.salesIqd, required this.expensesIqd});
  final int salesIqd;
  final int expensesIqd;

  int get estimatedRemainingIqd => salesIqd - expensesIqd;

  /// Null when sales are zero or not recorded.
  double? get expenseToSalesRatio =>
      salesIqd <= 0 ? null : expensesIqd / salesIqd;
}
