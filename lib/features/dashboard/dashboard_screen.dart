import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_settings.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/baghdad_time.dart';
import '../../core/money.dart';
import '../../domain/whatsapp_message.dart';
import '../../shared/category_icons.dart';
import '../../shared/share_helpers.dart';
import '../../shared/widgets.dart';
import '../expenses/expense_form_screen.dart';
import '../history/expense_details.dart';
import '../reports/report_exports.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider).user;
    final today = BaghdadTime.todayKey();
    final overview = ref.watch(dayOverviewProvider(today));
    final restaurant =
        ref.watch(restaurantNameProvider).value ?? defaultRestaurantName;
    final categories = ref.watch(categoriesProvider(false));

    return Scaffold(
      appBar: AppBar(
        title: Text(restaurant),
        actions: [
          IconButton(
            tooltip: 'قفل الجلسة',
            onPressed: () => ref.read(sessionProvider.notifier).signOut(),
            icon: const Icon(Icons.lock_outline_rounded),
          ),
        ],
      ),
      body: overview.when(
        loading: () => const LoadingBlock(),
        error: (e, _) => ErrorState(error: e),
        data: (ov) {
          final fin = ov.financials;
          final summary = ov.summary;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              _Header(
                userName: user?.name ?? '',
                today: today,
                locked: ov.isLocked,
              ),
              const SectionHeader(title: 'ملخص اليوم'),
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
                      label: 'مبيعات اليوم',
                      value: ov.salesIqd > 0
                          ? Money.iqd(ov.salesIqd)
                          : 'غير مسجلة',
                      icon: Icons.point_of_sale_rounded,
                      color: AppColors.income,
                      subtitle: 'اضغط لتسجيل المبيعات',
                      onTap: () => ref
                          .read(homeTabProvider.notifier)
                          .select(HomeTabs.sales),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: StatCard(
                      label: 'الرصيد المتبقي (تقديري)',
                      value: ov.salesIqd > 0
                          ? Money.iqd(fin.estimatedRemainingIqd)
                          : '—',
                      icon: Icons.account_balance_wallet_rounded,
                      color: AppColors.navySoft,
                      subtitle: fin.expenseToSalesRatio == null
                          ? 'المبيعات − الصرفيات'
                          : 'الصرف ${Money.percent(fin.expenseToSalesRatio!)} من المبيعات',
                    ),
                  ),
                ],
              ),
              const SectionHeader(title: 'تسجيل صرف سريع'),
              categories.when(
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => Text('تعذر تحميل الفئات: $e'),
                data: (list) => GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.05,
                  children: [
                    ...list.map(
                      (c) => _CategoryButton(
                        label: c.name,
                        icon: CategoryIcons.iconFor(c.iconKey),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                ExpenseFormScreen.quick(category: c),
                          ),
                        ),
                      ),
                    ),
                    _CategoryButton(
                      label: 'إضافة صرف جديد',
                      icon: Icons.add_card_rounded,
                      highlighted: true,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const ExpenseFormScreen.custom(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SectionHeader(title: 'اختصارات'),
              Row(
                children: [
                  Expanded(
                    child: _ShortcutButton(
                      icon: Icons.insights_rounded,
                      label: 'التقرير اليومي',
                      onTap: () => ref
                          .read(homeTabProvider.notifier)
                          .select(HomeTabs.reports),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _ShortcutButton(
                      icon: Icons.print_rounded,
                      label: 'طباعة اليوم',
                      onTap: () => _printToday(context, ref, ov),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _ShortcutButton(
                      icon: Icons.chat_rounded,
                      label: 'واتساب',
                      onTap: () => _shareSummary(context, ref, ov),
                    ),
                  ),
                ],
              ),
              SectionHeader(
                title: 'آخر العمليات',
                trailing: TextButton(
                  onPressed: () => ref
                      .read(homeTabProvider.notifier)
                      .select(HomeTabs.history),
                  child: const Text('عرض الكل'),
                ),
              ),
              if (ov.expenses.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: EmptyState(
                      icon: Icons.inbox_rounded,
                      message: 'لا توجد صرفيات مسجلة اليوم',
                    ),
                  ),
                )
              else
                ...ov.expenses
                    .take(5)
                    .map(
                      (e) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          child: ListTile(
                            onTap: () => showExpenseDetails(context, e),
                            title: Text(
                              e.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              '${e.categoryName ?? 'بدون فئة'} • ${BaghdadTime.displayTime(e.createdAt)}',
                            ),
                            trailing: Text(
                              Money.iqd(e.amountIqd),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppColors.expense,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _printToday(
    BuildContext context,
    WidgetRef ref,
    DayOverview ov,
  ) async {
    try {
      await printPeriodReport(
        ref,
        periodLabel: 'يوم ${BaghdadTime.displayDate(ov.businessDate)}',
        expenses: ov.expenses,
        salesIqd: ov.salesIqd > 0 ? ov.salesIqd : null,
      );
    } catch (e) {
      if (context.mounted) showExportError(context, e);
    }
  }

  Future<void> _shareSummary(
    BuildContext context,
    WidgetRef ref,
    DayOverview ov,
  ) async {
    final restaurant = await ref.read(restaurantNameProvider.future);
    final number = await ref.read(whatsappNumberProvider.future);
    final message = buildDailySummaryMessage(
      restaurantName: restaurant,
      dateLabel: BaghdadTime.displayDate(ov.businessDate),
      expensesIqd: ov.summary.totalIqd,
      expenseCount: ov.summary.count,
      salesIqd: ov.salesIqd > 0 ? ov.salesIqd : null,
    );
    final outcome = await sendWhatsAppMessage(
      message: message,
      rawNumber: number,
    );
    if (context.mounted) reportWhatsAppOutcome(context, outcome);
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.userName,
    required this.today,
    required this.locked,
  });
  final String userName;
  final String today;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.navy, AppColors.navySoft],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'مرحباً ${userName.isEmpty ? '' : userName}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  BaghdadTime.displayDate(today),
                  style: const TextStyle(color: AppColors.gold, fontSize: 14),
                ),
              ],
            ),
          ),
          if (locked)
            const Chip(
              avatar: Icon(Icons.lock_rounded, size: 16, color: AppColors.navy),
              label: Text('اليوم مقفل'),
              backgroundColor: AppColors.gold,
            ),
        ],
      ),
    );
  }
}

class _CategoryButton extends StatelessWidget {
  const _CategoryButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.highlighted = false,
  });
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final fg = highlighted ? AppColors.navy : AppColors.navy;
    return Material(
      color: highlighted ? AppColors.goldSoft : Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: highlighted ? AppColors.gold : const Color(0xFFE6E8EF),
            ),
          ),
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: fg, size: 30),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: fg,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShortcutButton extends StatelessWidget {
  const _ShortcutButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 22),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
