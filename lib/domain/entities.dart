enum UserRole {
  admin,
  employee;

  String get label => this == UserRole.admin ? 'مدير' : 'موظف';

  static UserRole fromDb(String value) =>
      value == 'admin' ? UserRole.admin : UserRole.employee;

  String get dbValue => name;
}

enum ExpenseStatus {
  active,
  cancelled;

  static ExpenseStatus fromDb(String value) =>
      value == 'cancelled' ? ExpenseStatus.cancelled : ExpenseStatus.active;
}

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.role,
    required this.isActive,
    required this.createdAt,
  });

  final int id;
  final String name;
  final UserRole role;
  final bool isActive;
  final DateTime createdAt;

  bool get isAdmin => role == UserRole.admin;
}

class ExpenseCategory {
  const ExpenseCategory({
    required this.id,
    required this.name,
    required this.iconKey,
    required this.isActive,
    required this.sortOrder,
  });

  final int id;
  final String name;
  final String iconKey;
  final bool isActive;
  final int sortOrder;
}

class Expense {
  const Expense({
    required this.id,
    required this.transactionId,
    required this.title,
    required this.amountIqd,
    required this.businessDate,
    required this.createdAt,
    required this.registeredBy,
    required this.registeredByName,
    required this.status,
    required this.isCustom,
    this.categoryId,
    this.categoryName,
    this.notes,
    this.updatedAt,
    this.cancelledAt,
    this.cancelReason,
  });

  final int id;
  final String transactionId;
  final int? categoryId;
  final String? categoryName;
  final String title;
  final int amountIqd;
  final String businessDate; // YYYY-MM-DD in Baghdad time
  final DateTime
  createdAt; // UTC, original registration timestamp (never changed)
  final DateTime? updatedAt;
  final String? notes;
  final int registeredBy;
  final String? registeredByName;
  final ExpenseStatus status;
  final DateTime? cancelledAt;
  final String? cancelReason;
  final bool isCustom;

  bool get isActive => status == ExpenseStatus.active;

  Expense copyWith({
    String? title,
    int? amountIqd,
    int? categoryId,
    String? categoryName,
    String? notes,
    DateTime? updatedAt,
    ExpenseStatus? status,
    DateTime? cancelledAt,
    String? cancelReason,
  }) {
    return Expense(
      id: id,
      transactionId: transactionId,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      title: title ?? this.title,
      amountIqd: amountIqd ?? this.amountIqd,
      businessDate: businessDate,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      notes: notes ?? this.notes,
      registeredBy: registeredBy,
      registeredByName: registeredByName,
      status: status ?? this.status,
      cancelledAt: cancelledAt ?? this.cancelledAt,
      cancelReason: cancelReason ?? this.cancelReason,
      isCustom: isCustom,
    );
  }
}

class DailySales {
  const DailySales({
    required this.businessDate,
    required this.salesIqd,
    required this.updatedAt,
  });
  final String businessDate;
  final int salesIqd;
  final DateTime updatedAt;
}

class DailyClosing {
  const DailyClosing({
    required this.businessDate,
    required this.lockedAt,
    required this.lockedBy,
    required this.salesSnapshotIqd,
    required this.expensesSnapshotIqd,
  });
  final String businessDate;
  final DateTime lockedAt;
  final int lockedBy;
  final int salesSnapshotIqd;
  final int expensesSnapshotIqd;

  int get remainingSnapshotIqd => salesSnapshotIqd - expensesSnapshotIqd;
}

class AuditEntry {
  const AuditEntry({
    required this.id,
    required this.action,
    required this.entity,
    required this.entityId,
    required this.userId,
    required this.userName,
    required this.createdAt,
    required this.details,
  });
  final int id;
  final String action;
  final String entity;
  final String entityId;
  final int? userId;
  final String? userName;
  final DateTime createdAt;
  final String details;
}

/// Inclusive date-range query. Dates are "YYYY-MM-DD" in Baghdad time.
class ExpenseQuery {
  const ExpenseQuery({
    required this.fromKey,
    required this.toKey,
    this.categoryId,
    this.search,
    this.minAmount,
    this.maxAmount,
    this.includeCancelled = false,
  });

  final String fromKey;
  final String toKey;
  final int? categoryId;
  final String? search;
  final int? minAmount;
  final int? maxAmount;
  final bool includeCancelled;

  @override
  bool operator ==(Object other) =>
      other is ExpenseQuery &&
      other.fromKey == fromKey &&
      other.toKey == toKey &&
      other.categoryId == categoryId &&
      other.search == search &&
      other.minAmount == minAmount &&
      other.maxAmount == maxAmount &&
      other.includeCancelled == includeCancelled;

  @override
  int get hashCode => Object.hash(
    fromKey,
    toKey,
    categoryId,
    search,
    minAmount,
    maxAmount,
    includeCancelled,
  );
}
