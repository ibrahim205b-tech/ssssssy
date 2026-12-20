import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../application/finance_service.dart';
import '../core/baghdad_time.dart';
import '../data/sqlite_repositories.dart';
import '../domain/entities.dart';
import '../domain/expense_summary.dart';
import '../domain/repositories.dart';

// ---- infrastructure, overridden in main() ----

final databaseProvider = Provider<Database>(
  (ref) => throw UnimplementedError('databaseProvider'),
);
final sharedPrefsProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPrefsProvider'),
);

// ---- repositories and services ----

final userRepositoryProvider = Provider<UserRepository>(
  (ref) => SqliteUserRepository(ref.watch(databaseProvider)),
);
final categoryRepositoryProvider = Provider<CategoryRepository>(
  (ref) => SqliteCategoryRepository(ref.watch(databaseProvider)),
);
final expenseRepositoryProvider = Provider<ExpenseRepository>(
  (ref) => SqliteExpenseRepository(ref.watch(databaseProvider)),
);
final financeRepositoryProvider = Provider<FinanceRepository>(
  (ref) => SqliteFinanceRepository(ref.watch(databaseProvider)),
);
final auditRepositoryProvider = Provider<AuditRepository>(
  (ref) => SqliteAuditRepository(ref.watch(databaseProvider)),
);
final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SqliteSettingsRepository(ref.watch(databaseProvider)),
);

final financeServiceProvider = Provider<FinanceService>(
  (ref) => FinanceService(
    expenses: ref.watch(expenseRepositoryProvider),
    finance: ref.watch(financeRepositoryProvider),
  ),
);

// ---- data freshness ----

/// Incremented after every write. Read-side providers watch it and reload,
/// so the dashboard, history and reports update immediately after any change.
class DataVersion extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

final dataVersionProvider = NotifierProvider<DataVersion, int>(DataVersion.new);

// ---- session ----

class AppSession {
  const AppSession({this.user, this.backgroundedAt});
  final AppUser? user;
  final DateTime? backgroundedAt;
}

class SessionController extends Notifier<AppSession> {
  /// Sessions lock after this long in the background.
  static const Duration autoLockAfter = Duration(minutes: 5);

  @override
  AppSession build() => const AppSession();

  void signIn(AppUser user) => state = AppSession(user: user);

  void signOut() => state = const AppSession();

  void markBackgrounded() {
    if (state.user != null) {
      state = AppSession(user: state.user, backgroundedAt: DateTime.now());
    }
  }

  /// Called on resume. Locks the session if the app was in the background too long.
  void onResumed() {
    final since = state.backgroundedAt;
    if (since != null && DateTime.now().difference(since) >= autoLockAfter) {
      signOut();
    } else {
      state = AppSession(user: state.user);
    }
  }
}

final sessionProvider = NotifierProvider<SessionController, AppSession>(
  SessionController.new,
);

// ---- read models ----

final usersExistProvider = FutureProvider<bool>((ref) {
  ref.watch(dataVersionProvider);
  return ref.watch(userRepositoryProvider).hasAnyUser();
});

final usersProvider = FutureProvider<List<AppUser>>((ref) {
  ref.watch(dataVersionProvider);
  return ref.watch(userRepositoryProvider).listUsers();
});

final categoriesProvider = FutureProvider.family<List<ExpenseCategory>, bool>((
  ref,
  includeInactive,
) {
  ref.watch(dataVersionProvider);
  return ref
      .watch(categoryRepositoryProvider)
      .list(includeInactive: includeInactive);
});

final expensesProvider = FutureProvider.family<List<Expense>, ExpenseQuery>((
  ref,
  query,
) {
  ref.watch(dataVersionProvider);
  return ref.watch(expenseRepositoryProvider).query(query);
});

class DayOverview {
  const DayOverview({
    required this.businessDate,
    required this.expenses,
    required this.salesIqd,
    required this.closing,
  });

  final String businessDate;
  final List<Expense> expenses; // active only, newest first
  final int salesIqd;
  final DailyClosing? closing;

  ExpenseSummary get summary => ExpenseSummary.from(expenses);
  DailyFinancials get financials =>
      DailyFinancials(salesIqd: salesIqd, expensesIqd: summary.totalIqd);
  bool get isLocked => closing != null;
}

final dayOverviewProvider = FutureProvider.family<DayOverview, String>((
  ref,
  businessDate,
) async {
  ref.watch(dataVersionProvider);
  final expenses = await ref
      .watch(expenseRepositoryProvider)
      .query(ExpenseQuery(fromKey: businessDate, toKey: businessDate));
  final sales = await ref
      .watch(financeRepositoryProvider)
      .salesFor(businessDate);
  final closing = await ref
      .watch(financeRepositoryProvider)
      .closingFor(businessDate);
  return DayOverview(
    businessDate: businessDate,
    expenses: expenses,
    salesIqd: sales?.salesIqd ?? 0,
    closing: closing,
  );
});

final expenseByIdProvider = FutureProvider.family<Expense?, int>((ref, id) {
  ref.watch(dataVersionProvider);
  return ref.watch(expenseRepositoryProvider).findById(id);
});

final auditForEntityProvider =
    FutureProvider.family<List<AuditEntry>, (String, String)>((ref, key) {
      ref.watch(dataVersionProvider);
      return ref.watch(auditRepositoryProvider).forEntity(key.$1, key.$2);
    });

final todayKeyProvider = Provider<String>((ref) => BaghdadTime.todayKey());

/// Convenience: [ExpenseQuery] covering the whole Baghdad day [key].
ExpenseQuery dayQuery(String key) => ExpenseQuery(fromKey: key, toKey: key);
