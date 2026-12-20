import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/app_exception.dart';
import '../../core/baghdad_time.dart';
import '../../core/money.dart';
import '../../domain/entities.dart';
import '../../shared/category_icons.dart';
import '../../shared/share_helpers.dart';
import '../../shared/widgets.dart';
import '../expenses/expense_form_screen.dart';
import '../printing/receipt_actions.dart';

Future<void> showExpenseDetails(BuildContext context, Expense expense) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) =>
        _ExpenseDetailsSheet(expenseId: expense.id, fallback: expense),
  );
}

class _ExpenseDetailsSheet extends ConsumerWidget {
  const _ExpenseDetailsSheet({required this.expenseId, required this.fallback});
  final int expenseId;
  final Expense fallback;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expense = ref.watch(expenseByIdProvider(expenseId)).value ?? fallback;
    final user = ref.watch(sessionProvider).user;
    final isAdmin = user?.isAdmin ?? false;
    final audit = ref.watch(auditForEntityProvider(('expense', '$expenseId')));

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      minChildSize: 0.4,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        children: [
          Row(
            children: [
              Icon(
                CategoryIcons.iconFor(_iconKeyOf(expense)),
                color: AppColors.navy,
                size: 28,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  expense.title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy,
                  ),
                ),
              ),
              if (!expense.isActive)
                const Chip(
                  label: Text('ملغاة'),
                  backgroundColor: Color(0xFFFBE4E2),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            Money.iqd(expense.amountIqd),
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w900,
              color: expense.isActive ? AppColors.expense : AppColors.muted,
              decoration: expense.isActive ? null : TextDecoration.lineThrough,
            ),
          ),
          const SizedBox(height: 16),
          _Info(label: 'رقم العملية', value: expense.transactionId),
          _Info(label: 'الفئة', value: expense.categoryName ?? 'بدون فئة'),
          _Info(
            label: 'تاريخ اليوم التجاري',
            value: BaghdadTime.displayDate(expense.businessDate),
          ),
          _Info(
            label: 'وقت التسجيل الأصلي',
            value: BaghdadTime.displayDateTime(expense.createdAt),
          ),
          _Info(label: 'سجّله', value: expense.registeredByName ?? '—'),
          if (expense.notes != null)
            _Info(label: 'ملاحظات', value: expense.notes!),
          if (expense.updatedAt != null)
            _Info(
              label: 'آخر تعديل',
              value: BaghdadTime.displayDateTime(expense.updatedAt!),
            ),
          if (!expense.isActive) ...[
            _Info(label: 'سبب الإلغاء', value: expense.cancelReason ?? '—'),
            if (expense.cancelledAt != null)
              _Info(
                label: 'وقت الإلغاء',
                value: BaghdadTime.displayDateTime(expense.cancelledAt!),
              ),
          ],
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              OutlinedButton.icon(
                onPressed: () => _print(context, ref, expense),
                icon: const Icon(Icons.print_rounded),
                label: const Text('طباعة الإيصال'),
              ),
              OutlinedButton.icon(
                onPressed: () => _whatsapp(context, ref, expense),
                icon: const Icon(Icons.chat_rounded),
                label: const Text('واتساب'),
              ),
              if (isAdmin && expense.isActive) ...[
                OutlinedButton.icon(
                  onPressed: () => _edit(context, expense),
                  icon: const Icon(Icons.edit_rounded),
                  label: const Text('تعديل'),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.expense,
                    side: const BorderSide(color: AppColors.expense),
                  ),
                  onPressed: () => _cancel(context, ref, expense),
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('إلغاء الصرفية'),
                ),
              ],
            ],
          ),
          const SectionHeader(title: 'سجل التغييرات'),
          audit.when(
            loading: () => const LinearProgressIndicator(),
            error: (e, _) => Text('تعذر تحميل السجل: $e'),
            data: (entries) {
              if (entries.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(8),
                  child: Text('لا توجد تغييرات مسجلة'),
                );
              }
              return Column(
                children: entries.map((a) => _AuditTile(entry: a)).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  String _iconKeyOf(Expense e) => 'other';

  Future<void> _print(
    BuildContext context,
    WidgetRef ref,
    Expense expense,
  ) async {
    try {
      await printExpenseReceipt(ref, expense);
    } catch (_) {
      if (context.mounted) {
        showSnack(
          context,
          'تعذرت الطباعة. تحقق من الطابعة وحاول مرة أخرى',
          error: true,
        );
      }
    }
  }

  Future<void> _whatsapp(
    BuildContext context,
    WidgetRef ref,
    Expense expense,
  ) async {
    final outcome = await shareExpenseWhatsApp(ref, expense);
    if (context.mounted) reportWhatsAppOutcome(context, outcome);
  }

  Future<void> _edit(BuildContext context, Expense expense) async {
    final navigator = Navigator.of(context);
    final changed = await navigator.push<bool>(
      MaterialPageRoute(
        builder: (_) => ExpenseFormScreen.edit(expense: expense),
      ),
    );
    if (changed == true && navigator.canPop()) navigator.pop();
  }

  Future<void> _cancel(
    BuildContext context,
    WidgetRef ref,
    Expense expense,
  ) async {
    final reasonController = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إلغاء الصرفية'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'سيتم إلغاء "${expense.title}" بمبلغ ${Money.iqd(expense.amountIqd)}. السجل محفوظ ولن تُحذف البيانات.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                labelText: 'سبب الإلغاء (مطلوب)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('رجوع'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.expense),
            onPressed: () {
              if (reasonController.text.trim().isEmpty) return;
              Navigator.pop(dialogContext, reasonController.text.trim());
            },
            child: const Text('تأكيد الإلغاء'),
          ),
        ],
      ),
    );
    reasonController.dispose();
    if (reason == null || !context.mounted) return;

    final actor = ref.read(sessionProvider).user;
    if (actor == null) return;
    try {
      await ref
          .read(financeServiceProvider)
          .cancelExpense(actor: actor, id: expense.id, reason: reason);
      ref.read(dataVersionProvider.notifier).bump();
      if (context.mounted) {
        showSnack(context, 'تم إلغاء الصرفية');
        Navigator.of(context).pop();
      }
    } on AppException catch (e) {
      if (context.mounted) showSnack(context, e.message, error: true);
    }
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _AuditTile extends StatelessWidget {
  const _AuditTile({required this.entry});
  final AuditEntry entry;

  static const Map<String, String> _labels = {
    'expense_registered': 'تسجيل صرفية',
    'expense_updated': 'تعديل صرفية',
    'expense_cancelled': 'إلغاء صرفية',
    'sales_created': 'تسجيل مبيعات',
    'sales_updated': 'تعديل مبيعات',
    'day_locked': 'قفل اليوم',
    'day_unlocked': 'فتح اليوم',
  };

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      leading: const Icon(Icons.history_rounded, color: AppColors.gold),
      title: Text(_labels[entry.action] ?? entry.action),
      subtitle: Text(
        '${entry.userName ?? 'النظام'} • ${BaghdadTime.displayDateTime(entry.createdAt)}',
      ),
    );
  }
}
