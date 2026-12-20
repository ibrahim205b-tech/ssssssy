import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/app_exception.dart';
import '../../core/baghdad_time.dart';
import '../../core/money.dart';
import '../../domain/expense_summary.dart';
import '../../shared/widgets.dart';

class SalesScreen extends ConsumerStatefulWidget {
  const SalesScreen({super.key});

  @override
  ConsumerState<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends ConsumerState<SalesScreen> {
  String _dayKey = BaghdadTime.todayKey();

  void _moveDay(int delta) {
    final candidate = BaghdadTime.shiftKey(_dayKey, delta);
    if (candidate.compareTo(BaghdadTime.todayKey()) > 0) return;
    setState(() => _dayKey = candidate);
  }

  @override
  Widget build(BuildContext context) {
    final overview = ref.watch(dayOverviewProvider(_dayKey));
    final previous = ref.watch(
      dayOverviewProvider(BaghdadTime.shiftKey(_dayKey, -1)),
    );
    final isAdmin = ref.watch(sessionProvider).user?.isAdmin ?? false;
    final isToday = _dayKey == BaghdadTime.todayKey();

    return Scaffold(
      appBar: AppBar(title: const Text('المبيعات والرصيد')),
      body: overview.when(
        loading: () => const LoadingBlock(),
        error: (e, _) => ErrorState(error: e),
        data: (ov) {
          final readOnly = ov.isLocked && !isAdmin;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => _moveDay(-1),
                        icon: const Icon(Icons.chevron_right_rounded),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              BaghdadTime.displayDate(_dayKey),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppColors.navy,
                              ),
                            ),
                            Text(
                              isToday ? 'اليوم' : 'يوم سابق',
                              style: const TextStyle(color: AppColors.muted),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: isToday ? null : () => _moveDay(1),
                        icon: const Icon(Icons.chevron_left_rounded),
                      ),
                    ],
                  ),
                ),
              ),
              const SectionHeader(title: 'مبيعات اليوم'),
              _SalesEditor(
                key: ValueKey('$_dayKey-${ov.salesIqd}-${ov.isLocked}'),
                dayKey: _dayKey,
                initialSales: ov.salesIqd,
                readOnly: readOnly,
              ),
              const SectionHeader(title: 'الملخص المالي'),
              _FinancialCard(
                sales: ov.salesIqd,
                expenses: ov.summary.totalIqd,
                expenseCount: ov.summary.count,
              ),
              const SectionHeader(title: 'مقارنة باليوم السابق'),
              previous.when(
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => Text('تعذر تحميل بيانات اليوم السابق: $e'),
                data: (prev) => _ComparisonCard(current: ov, previous: prev),
              ),
              const SectionHeader(title: 'إغلاق اليوم'),
              _ClosingCard(overview: ov, isAdmin: isAdmin),
              const SizedBox(height: 12),
              const Text(
                'الرصيد المتبقي تقديري = المبيعات − الصرفيات المسجلة. وهو ليس صافي الربح المحاسبي المؤكد، لأنه لا يشمل التكاليف الأخرى مثل الرواتب والإيجار والبضاعة.',
                style: TextStyle(color: AppColors.muted, fontSize: 12.5),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SalesEditor extends ConsumerStatefulWidget {
  const _SalesEditor({
    super.key,
    required this.dayKey,
    required this.initialSales,
    required this.readOnly,
  });
  final String dayKey;
  final int initialSales;
  final bool readOnly;

  @override
  ConsumerState<_SalesEditor> createState() => _SalesEditorState();
}

class _SalesEditorState extends ConsumerState<_SalesEditor> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialSales > 0 ? Money.plain(widget.initialSales) : '',
  );
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final value = Money.parse(_controller.text);
    if (value == null) {
      showSnack(
        context,
        'أدخل مبلغ المبيعات (0 إذا لم تكن هناك مبيعات)',
        error: true,
      );
      return;
    }
    final actor = ref.read(sessionProvider).user;
    if (actor == null) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(financeServiceProvider)
          .saveSales(
            actor: actor,
            businessDate: widget.dayKey,
            salesIqd: value,
          );
      ref.read(dataVersionProvider.notifier).bump();
      if (mounted) showSnack(context, 'تم حفظ مبيعات اليوم');
    } on AppException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _controller,
              enabled: !widget.readOnly,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w800,
                color: AppColors.income,
              ),
              inputFormatters: [ThousandsFormatter()],
              decoration: InputDecoration(
                labelText: 'إجمالي مبيعات اليوم (${Money.currencyLabel})',
                helperText: widget.readOnly
                    ? 'اليوم مقفل. التعديل للمدير فقط'
                    : null,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: (_saving || widget.readOnly) ? null : _save,
              child: Text(_saving ? 'جارٍ الحفظ...' : 'حفظ المبيعات'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FinancialCard extends StatelessWidget {
  const _FinancialCard({
    required this.sales,
    required this.expenses,
    required this.expenseCount,
  });
  final int sales;
  final int expenses;
  final int expenseCount;

  @override
  Widget build(BuildContext context) {
    final remaining = sales - expenses;
    final ratio = sales <= 0 ? null : expenses / sales;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _line(
              'المبيعات',
              sales > 0 ? Money.iqd(sales) : 'غير مسجلة',
              AppColors.income,
            ),
            _line(
              'الصرفيات ($expenseCount عملية)',
              Money.iqd(expenses),
              AppColors.expense,
            ),
            const Divider(height: 24),
            _line(
              'الرصيد المتبقي (تقديري)',
              sales > 0 ? Money.iqd(remaining) : '—',
              remaining >= 0 ? AppColors.navy : AppColors.expense,
            ),
            _line(
              'نسبة الصرف من المبيعات',
              ratio == null ? '—' : Money.percent(ratio),
              AppColors.navy,
            ),
          ],
        ),
      ),
    );
  }

  Widget _line(String label, String value, Color color) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.muted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w800,
            fontSize: 16,
          ),
        ),
      ],
    ),
  );
}

class _ComparisonCard extends StatelessWidget {
  const _ComparisonCard({required this.current, required this.previous});
  final DayOverview current;
  final DayOverview previous;

  String _delta(int now, int before) {
    if (before == 0) return now == 0 ? 'بدون تغيير' : 'جديد';
    final change = (now - before) / before;
    final sign = change >= 0 ? '▲' : '▼';
    return '$sign ${Money.percent(change.abs())}';
  }

  @override
  Widget build(BuildContext context) {
    final prevSummary = ExpenseSummary.from(previous.expenses);
    final prevRemaining = previous.salesIqd - prevSummary.totalIqd;
    final curRemaining = current.salesIqd - current.summary.totalIqd;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _row(
              'المبيعات',
              Money.iqd(previous.salesIqd),
              _delta(current.salesIqd, previous.salesIqd),
            ),
            _row(
              'الصرفيات',
              Money.iqd(prevSummary.totalIqd),
              _delta(current.summary.totalIqd, prevSummary.totalIqd),
            ),
            _row(
              'الرصيد التقديري',
              Money.iqd(prevRemaining),
              _delta(curRemaining, prevRemaining),
            ),
            const SizedBox(height: 6),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                'القيم أعلاه لليوم السابق (${BaghdadTime.displayDate(previous.businessDate)})',
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String prevValue, String delta) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.muted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Text(prevValue, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(width: 10),
        SizedBox(
          width: 90,
          child: Text(
            delta,
            textAlign: TextAlign.end,
            style: const TextStyle(
              color: AppColors.navySoft,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}

class _ClosingCard extends ConsumerStatefulWidget {
  const _ClosingCard({required this.overview, required this.isAdmin});
  final DayOverview overview;
  final bool isAdmin;

  @override
  ConsumerState<_ClosingCard> createState() => _ClosingCardState();
}

class _ClosingCardState extends ConsumerState<_ClosingCard> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, String success) async {
    setState(() => _busy = true);
    try {
      await action();
      ref.read(dataVersionProvider.notifier).bump();
      if (mounted) showSnack(context, success);
    } on AppException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirm(String title, String body) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('رجوع'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final closing = widget.overview.closing;
    final actor = ref.read(sessionProvider).user;
    final dayKey = widget.overview.businessDate;

    if (closing == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'اليوم مفتوح. يمكن للمدير قفله بعد مراجعة المبيعات والصرفيات.',
                style: TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: (!widget.isAdmin || _busy || actor == null)
                    ? null
                    : () async {
                        final ok = await _confirm(
                          'قفل اليوم',
                          'بعد القفل لن يمكن تعديل المبيعات أو الصرفيات لهذا اليوم إلا بصلاحية المدير. هل تريد المتابعة؟',
                        );
                        if (!ok) return;
                        await _run(
                          () => ref
                              .read(financeServiceProvider)
                              .lockDay(actor: actor, businessDate: dayKey),
                          'تم قفل اليوم',
                        );
                      },
                icon: const Icon(Icons.lock_outline_rounded),
                label: Text(
                  widget.isAdmin ? 'قفل اليوم' : 'قفل اليوم (للمدير فقط)',
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.lock_rounded, color: AppColors.gold),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'اليوم مقفل منذ ${BaghdadTime.displayDateTime(closing.lockedAt)}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'لقطة الإقفال: مبيعات ${Money.iqd(closing.salesSnapshotIqd)} • صرفيات ${Money.iqd(closing.expensesSnapshotIqd)} • رصيد تقديري ${Money.iqd(closing.remainingSnapshotIqd)}',
              style: const TextStyle(color: AppColors.muted, fontSize: 13),
            ),
            if (widget.isAdmin) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: (_busy || actor == null)
                    ? null
                    : () async {
                        final ok = await _confirm(
                          'فتح اليوم مجدداً',
                          'سيتم تسجيل فتح اليوم في سجل التغييرات. هل تريد المتابعة؟',
                        );
                        if (!ok) return;
                        await _run(
                          () => ref
                              .read(financeServiceProvider)
                              .unlockDay(actor: actor, businessDate: dayKey),
                          'تم فتح اليوم',
                        );
                      },
                icon: const Icon(Icons.lock_open_rounded),
                label: const Text('فتح اليوم (مدير)'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
