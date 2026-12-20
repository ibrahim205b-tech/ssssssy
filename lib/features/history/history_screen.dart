import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/baghdad_time.dart';
import '../../core/money.dart';
import '../../domain/entities.dart';
import '../../shared/category_icons.dart';
import '../../shared/widgets.dart';
import 'expense_details.dart';

enum HistoryPeriod { today, week, month, all }

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  final _searchController = TextEditingController();
  HistoryPeriod _period = HistoryPeriod.today;
  int? _categoryId;
  int? _minAmount;
  int? _maxAmount;
  bool _showCancelled = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  ExpenseQuery _query(String today) {
    final (from, to) = switch (_period) {
      HistoryPeriod.today => (today, today),
      HistoryPeriod.week => (BaghdadTime.shiftKey(today, -6), today),
      HistoryPeriod.month => ('${today.substring(0, 8)}01', today),
      HistoryPeriod.all => ('2000-01-01', '2100-12-31'),
    };
    return ExpenseQuery(
      fromKey: from,
      toKey: to,
      categoryId: _categoryId,
      search: _searchController.text,
      minAmount: _minAmount,
      maxAmount: _maxAmount,
      includeCancelled: _showCancelled,
    );
  }

  Future<void> _openFilters() async {
    final categories = await ref.read(categoriesProvider(true).future);
    if (!mounted) return;
    final result = await showModalBottomSheet<_Filters>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _FilterSheet(
        categories: categories,
        current: _Filters(_categoryId, _minAmount, _maxAmount, _showCancelled),
      ),
    );
    if (result == null) return;
    setState(() {
      _categoryId = result.categoryId;
      _minAmount = result.minAmount;
      _maxAmount = result.maxAmount;
      _showCancelled = result.showCancelled;
    });
  }

  @override
  Widget build(BuildContext context) {
    final today = BaghdadTime.todayKey();
    final query = _query(today);
    final expenses = ref.watch(expensesProvider(query));
    final user = ref.watch(sessionProvider).user;

    final hasFilters =
        _categoryId != null ||
        _minAmount != null ||
        _maxAmount != null ||
        _showCancelled;

    return Scaffold(
      appBar: AppBar(
        title: const Text('السجل'),
        actions: [
          IconButton(
            tooltip: 'تصفية',
            onPressed: _openFilters,
            icon: Badge(
              isLabelVisible: hasFilters,
              child: const Icon(Icons.tune_rounded),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'بحث باسم الصرف أو الملاحظات أو رقم العملية',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () =>
                            setState(() => _searchController.clear()),
                      ),
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: HistoryPeriod.values.map((p) {
                final selected = p == _period;
                return Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: ChoiceChip(
                    label: Text(_periodLabel(p)),
                    selected: selected,
                    selectedColor: AppColors.navy,
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : AppColors.navy,
                      fontWeight: FontWeight.w700,
                    ),
                    onSelected: (_) => setState(() => _period = p),
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: expenses.when(
              loading: () => const LoadingBlock(),
              error: (e, _) => ErrorState(error: e),
              data: (list) {
                if (list.isEmpty) {
                  return const EmptyState(
                    icon: Icons.receipt_long_outlined,
                    message: 'لا توجد صرفيات مطابقة للبحث',
                  );
                }
                final total = list
                    .where((e) => e.isActive)
                    .fold<int>(0, (s, e) => s + e.amountIqd);
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 4,
                      ),
                      child: Row(
                        children: [
                          Text(
                            '${list.length} عملية',
                            style: const TextStyle(color: AppColors.muted),
                          ),
                          const Spacer(),
                          Text(
                            'الإجمالي: ${Money.iqd(total)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.navy,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                        itemCount: list.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) => _ExpenseTile(
                          expense: list[index],
                          onTap: () => showExpenseDetails(context, list[index]),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          if (user == null) const SizedBox.shrink(),
        ],
      ),
    );
  }

  String _periodLabel(HistoryPeriod p) => switch (p) {
    HistoryPeriod.today => 'اليوم',
    HistoryPeriod.week => 'آخر 7 أيام',
    HistoryPeriod.month => 'هذا الشهر',
    HistoryPeriod.all => 'الكل',
  };
}

class _ExpenseTile extends StatelessWidget {
  const _ExpenseTile({required this.expense, required this.onTap});
  final Expense expense;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final active = expense.isActive;
    return Card(
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: CircleAvatar(
          backgroundColor: AppColors.goldSoft,
          child: Icon(
            CategoryIcons.iconFor('other'),
            color: AppColors.navy,
            size: 20,
          ),
        ),
        title: Text(
          expense.title,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            decoration: active ? null : TextDecoration.lineThrough,
            color: active ? AppColors.navy : AppColors.muted,
          ),
        ),
        subtitle: Text(
          '${expense.categoryName ?? 'بدون فئة'} • ${BaghdadTime.displayDate(expense.businessDate)} ${BaghdadTime.displayTime(expense.createdAt)}',
          style: const TextStyle(fontSize: 12),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              Money.iqd(expense.amountIqd),
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: active ? AppColors.expense : AppColors.muted,
              ),
            ),
            if (!active)
              const Text(
                'ملغاة',
                style: TextStyle(
                  color: AppColors.expense,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Filters {
  const _Filters(
    this.categoryId,
    this.minAmount,
    this.maxAmount,
    this.showCancelled,
  );
  final int? categoryId;
  final int? minAmount;
  final int? maxAmount;
  final bool showCancelled;
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.categories, required this.current});
  final List<ExpenseCategory> categories;
  final _Filters current;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late int? _categoryId = widget.current.categoryId;
  late final _min = TextEditingController(
    text: widget.current.minAmount?.toString() ?? '',
  );
  late final _max = TextEditingController(
    text: widget.current.maxAmount?.toString() ?? '',
  );
  late bool _showCancelled = widget.current.showCancelled;

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'تصفية النتائج',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<int?>(
            initialValue: _categoryId,
            decoration: const InputDecoration(labelText: 'الفئة'),
            items: [
              const DropdownMenuItem<int?>(
                value: null,
                child: Text('كل الفئات'),
              ),
              ...widget.categories.map(
                (c) => DropdownMenuItem<int?>(value: c.id, child: Text(c.name)),
              ),
            ],
            onChanged: (v) => setState(() => _categoryId = v),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _min,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'أقل مبلغ'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _max,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'أعلى مبلغ'),
                ),
              ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('إظهار الصرفيات الملغاة'),
            value: _showCancelled,
            onChanged: (v) => setState(() => _showCancelled = v),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(
                    context,
                    const _Filters(null, null, null, false),
                  ),
                  child: const Text('مسح'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.pop(
                    context,
                    _Filters(
                      _categoryId,
                      Money.parse(_min.text),
                      Money.parse(_max.text),
                      _showCancelled,
                    ),
                  ),
                  child: const Text('تطبيق'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
