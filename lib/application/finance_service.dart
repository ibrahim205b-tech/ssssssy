import '../core/app_exception.dart';
import '../core/baghdad_time.dart';
import '../domain/entities.dart';
import '../domain/expense_summary.dart';
import '../domain/repositories.dart';

/// Business rules that sit on top of the repositories:
///  * only administrators may edit or cancel expenses, lock days, or unlock days;
///  * a locked day can only be changed by an administrator;
///  * every write is audited (the repositories write the audit rows in the same transaction).
class FinanceService {
  FinanceService({required this.expenses, required this.finance});

  final ExpenseRepository expenses;
  final FinanceRepository finance;

  Future<void> _assertDayWritable(AppUser actor, String businessDate) async {
    final closing = await finance.closingFor(businessDate);
    if (closing != null && !actor.isAdmin) {
      throw const AppException('هذا اليوم مقفل. التعديل يحتاج صلاحية المدير');
    }
  }

  Future<Expense> registerExpense({
    required AppUser actor,
    required String requestId,
    required String title,
    required int amountIqd,
    int? categoryId,
    String? notes,
    bool isCustom = false,
    DateTime? nowUtc,
  }) async {
    final now = nowUtc ?? DateTime.now().toUtc();
    await _assertDayWritable(actor, BaghdadTime.businessDateOf(now));
    return expenses.register(
      requestId: requestId,
      title: title,
      amountIqd: amountIqd,
      categoryId: categoryId,
      notes: notes,
      isCustom: isCustom,
      registeredBy: actor.id,
      nowUtc: now,
    );
  }

  Future<Expense> updateExpense({
    required AppUser actor,
    required int id,
    required String title,
    required int amountIqd,
    required int? categoryId,
    required String? notes,
    DateTime? nowUtc,
  }) async {
    if (!actor.isAdmin) {
      throw const AppException('تعديل الصرفيات متاح للمدير فقط');
    }
    final existing = await expenses.findById(id);
    if (existing == null) throw const AppException('الصرفية غير موجودة');
    await _assertDayWritable(actor, existing.businessDate);
    return expenses.update(
      id: id,
      title: title,
      amountIqd: amountIqd,
      categoryId: categoryId,
      notes: notes,
      userId: actor.id,
      nowUtc: nowUtc ?? DateTime.now().toUtc(),
    );
  }

  Future<Expense> cancelExpense({
    required AppUser actor,
    required int id,
    required String reason,
    DateTime? nowUtc,
  }) async {
    if (!actor.isAdmin) {
      throw const AppException('إلغاء الصرفيات متاح للمدير فقط');
    }
    final existing = await expenses.findById(id);
    if (existing == null) throw const AppException('الصرفية غير موجودة');
    await _assertDayWritable(actor, existing.businessDate);
    return expenses.cancel(
      id: id,
      reason: reason,
      userId: actor.id,
      nowUtc: nowUtc ?? DateTime.now().toUtc(),
    );
  }

  Future<void> saveSales({
    required AppUser actor,
    required String businessDate,
    required int salesIqd,
    DateTime? nowUtc,
  }) async {
    await _assertDayWritable(actor, businessDate);
    await finance.saveSales(
      businessDate: businessDate,
      salesIqd: salesIqd,
      userId: actor.id,
      nowUtc: nowUtc ?? DateTime.now().toUtc(),
    );
  }

  Future<void> lockDay({
    required AppUser actor,
    required String businessDate,
    DateTime? nowUtc,
  }) async {
    if (!actor.isAdmin) throw const AppException('قفل اليوم متاح للمدير فقط');
    if (await finance.closingFor(businessDate) != null) {
      throw const AppException('هذا اليوم مقفل مسبقاً');
    }
    final dayExpenses = await expenses.query(
      ExpenseQuery(fromKey: businessDate, toKey: businessDate),
    );
    final sales = await finance.salesFor(businessDate);
    final summary = ExpenseSummary.from(dayExpenses);
    await finance.lockDay(
      businessDate: businessDate,
      userId: actor.id,
      nowUtc: nowUtc ?? DateTime.now().toUtc(),
      salesSnapshotIqd: sales?.salesIqd ?? 0,
      expensesSnapshotIqd: summary.totalIqd,
    );
  }

  Future<void> unlockDay({
    required AppUser actor,
    required String businessDate,
    DateTime? nowUtc,
  }) async {
    if (!actor.isAdmin) throw const AppException('فتح اليوم متاح للمدير فقط');
    await finance.unlockDay(
      businessDate: businessDate,
      userId: actor.id,
      nowUtc: nowUtc ?? DateTime.now().toUtc(),
    );
  }
}
