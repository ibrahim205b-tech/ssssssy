import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_settings.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/baghdad_time.dart';
import '../../core/money.dart';
import '../../domain/entities.dart';
import '../../domain/expense_summary.dart';
import '../../domain/whatsapp_message.dart';
import '../../shared/share_helpers.dart';
import '../../shared/widgets.dart';
import '../history/expense_details.dart';
import '../printing/pdf_documents.dart';
import 'report_exports.dart';

enum ReportPeriod { today, yesterday, week, month, custom }

final salesRangeProvider =
    FutureProvider.family<List<DailySales>, (String, String)>((ref, range) {
      ref.watch(dataVersionProvider);
      return ref
          .watch(financeRepositoryProvider)
          .salesBetween(range.$1, range.$2);
    });

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  ReportPeriod _period = ReportPeriod.today;
  String? _customFrom;
  String? _customTo;

  (String from, String to, String label) _range(String today) {
    switch (_period) {
      case ReportPeriod.today:
        return (today, today, 'اليوم ${BaghdadTime.displayDate(today)}');
      case ReportPeriod.yesterday:
        final y = BaghdadTime.shiftKey(today, -1);
        return (y, y, 'أمس ${BaghdadTime.displayDate(y)}');
      case ReportPeriod.week:
        final from = BaghdadTime.shiftKey(today, -6);
        return (
          from,
          today,
          'آخر 7 أيام (${BaghdadTime.displayDate(from)} - ${BaghdadTime.displayDate(today)})',
        );
      case ReportPeriod.month:
        final from = '${today.substring(0, 8)}01';
        return (from, today, 'شهر ${today.substring(0, 7)}');
      case ReportPeriod.custom:
        final from = _customFrom ?? today;
        final to = _customTo ?? today;
        return (
          from,
          to,
          'من ${BaghdadTime.displayDate(from)} إلى ${BaghdadTime.displayDate(to)}',
        );
    }
  }

  Future<void> _pickCustomRange() async {
    final today = BaghdadTime.fromKey(BaghdadTime.todayKey());
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: today.add(const Duration(days: 1)),
      initialDateRange: DateTimeRange(
        start: BaghdadTime.fromKey(_customFrom ?? BaghdadTime.todayKey()),
        end: BaghdadTime.fromKey(_customTo ?? BaghdadTime.todayKey()),
      ),
    );
    if (picked == null) return;
    setState(() {
      _customFrom = BaghdadTime.keyOf(picked.start);
      _customTo = BaghdadTime.keyOf(picked.end);
      _period = ReportPeriod.custom;
    });
  }

  @override
  Widget build(BuildContext context) {
    final today = BaghdadTime.todayKey();
    final (from, to, label) = _range(today);
    final expenses = ref.watch(
      expensesProvider(ExpenseQuery(fromKey: from, toKey: to)),
    );
    final sales = ref.watch(salesRangeProvider((from, to)));

    return Scaffold(
      appBar: AppBar(
        title: const Text('التقارير'),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.ios_share_rounded),
            tooltip: 'تصدير ومشاركة',
            onSelected: (action) =>
                _onAction(action, expenses.value ?? const [], label, from, to),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'print', child: Text('طباعة التقرير (A4)')),
              PopupMenuItem(value: 'pdf', child: Text('تصدير PDF')),
              PopupMenuItem(value: 'csv', child: Text('تصدير CSV')),
              PopupMenuItem(
                value: 'whatsapp',
                child: Text('إرسال الملخص عبر واتساب'),
              ),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final p in ReportPeriod.values)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ChoiceChip(
                      label: Text(_periodLabel(p)),
                      selected: _period == p,
                      selectedColor: AppColors.navy,
                      labelStyle: TextStyle(
                        color: _period == p ? Colors.white : AppColors.navy,
                        fontWeight: FontWeight.w700,
                      ),
                      onSelected: (_) {
                        if (p == ReportPeriod.custom) {
                          _pickCustomRange();
                        } else {
                          setState(() => _period = p);
                        }
                      },
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.muted,
              fontWeight: FontWeight.w600,
            ),
          ),
          expenses.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(40),
              child: LoadingBlock(),
            ),
            error: (e, _) => ErrorState(error: e),
            data: (list) {
              final summary = ExpenseSummary.from(list);
              final salesTotal =
                  sales.value?.fold<int>(0, (s, d) => s + d.salesIqd) ?? 0;
              final salesDays = sales.value?.length ?? 0;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SectionHeader(title: 'الملخص'),
                  Row(
                    children: [
                      Expanded(
                        child: StatCard(
                          label: 'إجمالي الصرفيات',
                          value: Money.iqd(summary.totalIqd),
                          icon: Icons.payments_rounded,
                          color: AppColors.expense,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: StatCard(
                          label: 'عدد العمليات',
                          value: '${summary.count}',
                          icon: Icons.receipt_long_rounded,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: StatCard(
                          label: 'المتوسط',
                          value: Money.iqd(summary.averageIqd),
                          icon: Icons.calculate_rounded,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: StatCard(
                          label: 'المبيعات المسجلة',
                          value: salesDays == 0
                              ? 'غير مسجلة'
                              : Money.iqd(salesTotal),
                          icon: Icons.point_of_sale_rounded,
                          color: AppColors.income,
                          subtitle: salesDays == 0 ? null : 'من $salesDays يوم',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: StatCard(
                          label: 'أعلى صرفية',
                          value: summary.highest == null
                              ? '—'
                              : Money.iqd(summary.highest!.amountIqd),
                          subtitle: summary.highest?.title,
                          icon: Icons.arrow_upward_rounded,
                          color: AppColors.expense,
                          onTap: summary.highest == null
                              ? null
                              : () => showExpenseDetails(
                                  context,
                                  summary.highest!,
                                ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: StatCard(
                          label: 'أدنى صرفية',
                          value: summary.lowest == null
                              ? '—'
                              : Money.iqd(summary.lowest!.amountIqd),
                          subtitle: summary.lowest?.title,
                          icon: Icons.arrow_downward_rounded,
                          color: AppColors.income,
                          onTap: summary.lowest == null
                              ? null
                              : () => showExpenseDetails(
                                  context,
                                  summary.lowest!,
                                ),
                        ),
                      ),
                    ],
                  ),
                  if (summary.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: EmptyState(
                        icon: Icons.insights_outlined,
                        message: 'لا توجد صرفيات في هذه الفترة',
                      ),
                    ),
                  if (!summary.isEmpty) ...[
                    const SectionHeader(title: 'الصرف حسب الأيام'),
                    _DailyBars(
                      totals: summary.totalsByDate,
                      from: from,
                      to: to,
                    ),
                    const SectionHeader(title: 'توزيع الفئات'),
                    ...summary.breakdown.map((b) => _BreakdownRow(item: b)),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  String _periodLabel(ReportPeriod p) => switch (p) {
    ReportPeriod.today => 'اليوم',
    ReportPeriod.yesterday => 'أمس',
    ReportPeriod.week => 'آخر 7 أيام',
    ReportPeriod.month => 'هذا الشهر',
    ReportPeriod.custom => 'فترة مخصصة',
  };

  Future<void> _onAction(
    String action,
    List<Expense> list,
    String label,
    String from,
    String to,
  ) async {
    final active = list.where((e) => e.isActive).toList();
    try {
      final salesList = await ref
          .read(financeRepositoryProvider)
          .salesBetween(from, to);
      final salesTotal = salesList.isEmpty
          ? null
          : salesList.fold<int>(0, (s, d) => s + d.salesIqd);
      switch (action) {
        case 'print':
          await printPeriodReport(
            ref,
            periodLabel: label,
            expenses: active,
            salesIqd: salesTotal,
          );
        case 'pdf':
          final restaurant = await ref.read(restaurantNameProvider.future);
          final bytes = await buildPdfForShare(
            restaurant,
            label,
            active,
            salesTotal,
          );
          await shareBytesFile(
            fileName: 'alhajji_report_${from}_$to.pdf',
            bytes: bytes,
            mimeType: 'application/pdf',
          );
        case 'csv':
          await shareTextFile(
            fileName: 'alhajji_expenses_${from}_$to.csv',
            content: buildExpensesCsv(active),
            mimeType: 'text/csv',
          );
        case 'whatsapp':
          final restaurant = await ref.read(restaurantNameProvider.future);
          final number = await ref.read(whatsappNumberProvider.future);
          final summary = ExpenseSummary.from(active);
          final outcome = await sendWhatsAppMessage(
            message: buildDailySummaryMessage(
              restaurantName: restaurant,
              dateLabel: label,
              expensesIqd: summary.totalIqd,
              expenseCount: summary.count,
              salesIqd: salesTotal,
            ),
            rawNumber: number,
          );
          if (mounted) reportWhatsAppOutcome(context, outcome);
      }
    } catch (e) {
      if (mounted) showExportError(context, e);
    }
  }
}

Future<List<int>> buildPdfForShare(
  String restaurant,
  String label,
  List<Expense> list,
  int? salesIqd,
) {
  return buildPeriodReportPdf(
    restaurantName: restaurant,
    periodLabel: label,
    summary: ExpenseSummary.from(list),
    expenses: list,
    salesIqd: salesIqd,
  );
}

class _DailyBars extends StatelessWidget {
  const _DailyBars({
    required this.totals,
    required this.from,
    required this.to,
  });
  final Map<String, int> totals;
  final String from;
  final String to;

  @override
  Widget build(BuildContext context) {
    final keys = BaghdadTime.rangeKeys(from, to);
    if (keys.length > 31) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'الرسم البياني متاح للفترات حتى 31 يوماً. الأرقام الإجمالية أعلاه تبقى دقيقة.',
          ),
        ),
      );
    }
    final maxValue = totals.values.fold<int>(0, (m, v) => v > m ? v : m);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
        child: SizedBox(
          height: 170,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: keys.map((k) {
              final value = totals[k] ?? 0;
              final ratio = maxValue == 0 ? 0.0 : value / maxValue;
              return Expanded(
                child: Tooltip(
                  message: '${BaghdadTime.displayDate(k)}: ${Money.iqd(value)}',
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: FractionallySizedBox(
                              heightFactor: ratio < 0.02 && value > 0
                                  ? 0.02
                                  : ratio,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: value > 0
                                      ? AppColors.navy
                                      : const Color(0xFFE6E8EF),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          BaghdadTime.displayDate(k).substring(8),
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({required this.item});
  final CategoryBreakdown item;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  '${item.count} • ${Money.percent(item.ratio)}',
                  style: const TextStyle(color: AppColors.muted, fontSize: 13),
                ),
                const SizedBox(width: 10),
                Text(
                  Money.iqd(item.totalIqd),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.expense,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: item.ratio,
                minHeight: 8,
                backgroundColor: const Color(0xFFE6E8EF),
                color: AppColors.gold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
