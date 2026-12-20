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
import '../printing/receipt_actions.dart';

enum _FormMode { quick, custom, edit }

/// One form for three flows: quick registration from a category tile,
/// a custom expense, and editing an existing expense (administrators).
class ExpenseFormScreen extends ConsumerStatefulWidget {
  const ExpenseFormScreen.quick({
    super.key,
    required ExpenseCategory this._category,
  }) : _mode = _FormMode.quick,
       _expense = null;

  const ExpenseFormScreen.custom({super.key})
    : _mode = _FormMode.custom,
      _category = null,
      _expense = null;

  const ExpenseFormScreen.edit({super.key, required Expense this._expense})
    : _mode = _FormMode.edit,
      _category = null;

  final _FormMode _mode;
  final ExpenseCategory? _category;
  final Expense? _expense;

  @override
  ConsumerState<ExpenseFormScreen> createState() => _ExpenseFormScreenState();
}

class _ExpenseFormScreenState extends ConsumerState<ExpenseFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();
  final _notesController = TextEditingController();
  // Stable for this screen instance: a double tap or retry reuses the same id, so no duplicate row is created.
  final String _requestId = DateTime.now().microsecondsSinceEpoch.toString();
  int? _categoryId;
  bool _saving = false;

  bool get _isEdit => widget._mode == _FormMode.edit;
  bool get _isCustom => widget._mode == _FormMode.custom;

  @override
  void initState() {
    super.initState();
    final e = widget._expense;
    if (e != null) {
      _titleController.text = e.title;
      _amountController.text = Money.plain(e.amountIqd);
      _notesController.text = e.notes ?? '';
      _categoryId = e.categoryId;
    }
    if (widget._category != null) _categoryId = widget._category!.id;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  String get _screenTitle {
    switch (widget._mode) {
      case _FormMode.quick:
        return widget._category!.name;
      case _FormMode.custom:
        return 'إضافة صرف جديد';
      case _FormMode.edit:
        return 'تعديل الصرفية';
    }
  }

  Future<void> _submit() async {
    if (_saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final amount = Money.parse(_amountController.text);
    if (amount == null || amount <= 0) {
      showSnack(context, 'المبلغ يجب أن يكون أكبر من صفر', error: true);
      return;
    }
    final service = ref.read(financeServiceProvider);
    final actor = ref.read(sessionProvider).user;
    if (actor == null) return;

    setState(() => _saving = true);
    try {
      if (_isEdit) {
        await service.updateExpense(
          actor: actor,
          id: widget._expense!.id,
          title: _titleController.text,
          amountIqd: amount,
          categoryId: _categoryId,
          notes: _notesController.text,
        );
        ref.read(dataVersionProvider.notifier).bump();
        if (mounted) {
          showSnack(context, 'تم حفظ التعديلات');
          Navigator.of(context).pop(true);
        }
        return;
      }

      final saved = await service.registerExpense(
        actor: actor,
        requestId: _requestId,
        title: _isCustom ? _titleController.text : widget._category!.name,
        amountIqd: amount,
        categoryId: _categoryId,
        notes: _notesController.text,
        isCustom: _isCustom,
      );
      ref.read(dataVersionProvider.notifier).bump();
      if (!mounted) return;
      await _showSuccess(saved);
      if (mounted) Navigator.of(context).pop(true);
    } on AppException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } catch (_) {
      if (mounted) {
        showSnack(
          context,
          'حدث خطأ غير متوقع، لم يتم حفظ الصرفية',
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _showSuccess(Expense saved) {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isDismissible: false,
      builder: (sheetContext) => _SuccessSheet(expense: saved, parentRef: ref),
    );
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider(true));
    return Scaffold(
      appBar: AppBar(title: Text(_screenTitle)),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (!_isEdit && !_isCustom && widget._category != null)
                _CategoryHeader(category: widget._category!),
              if (_isCustom || _isEdit) ...[
                TextFormField(
                  controller: _titleController,
                  decoration: const InputDecoration(labelText: 'اسم الصرف'),
                  textInputAction: TextInputAction.next,
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'الرجاء إدخال اسم الصرف'
                      : null,
                ),
                const SizedBox(height: 14),
              ],
              TextFormField(
                controller: _amountController,
                autofocus: true,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navy,
                ),
                decoration: InputDecoration(
                  labelText: 'المبلغ (${Money.currencyLabel})',
                  alignLabelWithHint: true,
                ),
                inputFormatters: [ThousandsFormatter()],
                validator: (v) {
                  final value = Money.parse(v ?? '');
                  if (value == null || value <= 0) {
                    return 'الرجاء إدخال مبلغ أكبر من صفر';
                  }
                  if (value > Money.maxAmountIqd) {
                    return 'المبلغ أكبر من الحد المسموح';
                  }
                  return null;
                },
              ),
              if (_isCustom || _isEdit) ...[
                const SizedBox(height: 14),
                categories.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => Text('تعذر تحميل الفئات: $e'),
                  data: (list) {
                    // Show active categories, plus the current one even if it was disabled later.
                    final options = list
                        .where((c) => c.isActive || c.id == _categoryId)
                        .toList();
                    return DropdownButtonFormField<int?>(
                      initialValue: options.any((c) => c.id == _categoryId)
                          ? _categoryId
                          : null,
                      decoration: const InputDecoration(
                        labelText: 'الفئة (اختياري)',
                      ),
                      items: [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text('بدون فئة'),
                        ),
                        ...options.map(
                          (c) => DropdownMenuItem<int?>(
                            value: c.id,
                            child: Row(
                              children: [
                                Icon(
                                  CategoryIcons.iconFor(c.iconKey),
                                  size: 18,
                                  color: AppColors.navy,
                                ),
                                const SizedBox(width: 8),
                                Text(c.isActive ? c.name : '${c.name} (معطلة)'),
                              ],
                            ),
                          ),
                        ),
                      ],
                      onChanged: (value) => setState(() => _categoryId = value),
                    );
                  },
                ),
              ],
              const SizedBox(height: 14),
              TextFormField(
                controller: _notesController,
                decoration: const InputDecoration(
                  labelText: 'ملاحظات (اختياري)',
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(
                    Icons.schedule_rounded,
                    size: 16,
                    color: AppColors.muted,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _isEdit
                        ? 'تاريخ العملية الأصلي: ${BaghdadTime.displayDate(widget._expense!.businessDate)}'
                        : 'التاريخ والوقت يُسجّلان تلقائياً من جهاز الكاشير',
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _saving ? null : _submit,
                child: _saving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : Text(_isEdit ? 'حفظ التعديلات' : 'تسجيل الصرفية'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryHeader extends StatelessWidget {
  const _CategoryHeader({required this.category});
  final ExpenseCategory category;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: AppColors.goldSoft,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Icon(
            CategoryIcons.iconFor(category.iconKey),
            color: AppColors.navy,
            size: 30,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              category.name,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: AppColors.navy,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SuccessSheet extends ConsumerStatefulWidget {
  const _SuccessSheet({required this.expense, required this.parentRef});
  final Expense expense;
  final WidgetRef parentRef;

  @override
  ConsumerState<_SuccessSheet> createState() => _SuccessSheetState();
}

class _SuccessSheetState extends ConsumerState<_SuccessSheet> {
  bool _working = false;

  Future<void> _print() async {
    setState(() => _working = true);
    try {
      await printExpenseReceipt(widget.parentRef, widget.expense);
    } catch (_) {
      if (mounted) {
        showSnack(
          context,
          'تعذرت الطباعة. تحقق من الطابعة وحاول مرة أخرى',
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _whatsapp() async {
    setState(() => _working = true);
    final outcome = await shareExpenseWhatsApp(
      widget.parentRef,
      widget.expense,
    );
    if (mounted) {
      setState(() => _working = false);
      reportWhatsAppOutcome(context, outcome);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.expense;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(
            Icons.check_circle_rounded,
            color: AppColors.income,
            size: 56,
          ),
          const SizedBox(height: 8),
          const Text(
            'تم تسجيل الصرفية',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            Money.iqd(e.amountIqd),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w900,
              color: AppColors.expense,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'رقم العملية: ${e.transactionId}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: _working ? null : _print,
            icon: const Icon(Icons.print_rounded),
            label: const Text('طباعة الإيصال'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _working ? null : _whatsapp,
            icon: const Icon(Icons.chat_rounded),
            label: const Text('إرسال عبر واتساب'),
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: _working ? null : () => Navigator.of(context).pop(),
            child: const Text('تم'),
          ),
        ],
      ),
    );
  }
}
