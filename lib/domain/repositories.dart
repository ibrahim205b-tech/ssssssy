import 'entities.dart';

abstract class UserRepository {
  Future<bool> hasAnyUser();
  Future<List<AppUser>> listUsers();
  Future<AppUser?> findById(int id);

  /// Returns the active user whose PIN matches, or null.
  Future<AppUser?> authenticateByPin(String pin);

  /// Creates a user. Throws [AppException] if the PIN is already used.
  Future<AppUser> createUser({
    required String name,
    required UserRole role,
    required String pin,
  });

  Future<void> resetPin({required int userId, required String newPin});
  Future<void> setActive({required int userId, required bool active});
  Future<int> countActiveAdmins();
}

abstract class CategoryRepository {
  Future<List<ExpenseCategory>> list({bool includeInactive = false});
  Future<ExpenseCategory> create({
    required String name,
    required String iconKey,
  });
  Future<void> rename({required int id, required String name});
  Future<void> setIcon({required int id, required String iconKey});
  Future<void> setActive({required int id, required bool active});
}

abstract class ExpenseRepository {
  /// Registers an expense. [requestId] makes the call idempotent: a repeated submission
  /// with the same id returns the already-saved expense instead of creating a duplicate.
  Future<Expense> register({
    required String requestId,
    required String title,
    required int amountIqd,
    required int registeredBy,
    required DateTime nowUtc,
    int? categoryId,
    String? notes,
    bool isCustom = false,
  });

  Future<List<Expense>> query(ExpenseQuery query);
  Future<Expense?> findById(int id);

  /// Updates editable fields and records an audit entry with the old and new values.
  Future<Expense> update({
    required int id,
    required String title,
    required int amountIqd,
    required int? categoryId,
    required String? notes,
    required int userId,
    required DateTime nowUtc,
  });

  /// Soft-cancels an expense. The row is kept for audit history.
  Future<Expense> cancel({
    required int id,
    required String reason,
    required int userId,
    required DateTime nowUtc,
  });
}

abstract class FinanceRepository {
  Future<DailySales?> salesFor(String businessDate);
  Future<List<DailySales>> salesBetween(String fromKey, String toKey);
  Future<void> saveSales({
    required String businessDate,
    required int salesIqd,
    required int userId,
    required DateTime nowUtc,
  });

  Future<DailyClosing?> closingFor(String businessDate);
  Future<void> lockDay({
    required String businessDate,
    required int userId,
    required DateTime nowUtc,
    required int salesSnapshotIqd,
    required int expensesSnapshotIqd,
  });
  Future<void> unlockDay({
    required String businessDate,
    required int userId,
    required DateTime nowUtc,
  });
}

abstract class AuditRepository {
  Future<List<AuditEntry>> forEntity(String entity, String entityId);
  Future<List<AuditEntry>> recent({int limit = 100});
}

abstract class SettingsRepository {
  Future<String?> get(String key);
  Future<void> set(String key, String value);
}
