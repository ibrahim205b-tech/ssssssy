import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:alhajji_expenses/data/database.dart';
import 'package:alhajji_expenses/data/sqlite_repositories.dart';
import 'package:alhajji_expenses/application/finance_service.dart';
import 'package:alhajji_expenses/domain/entities.dart';

/// Opens a real SQLite engine (FFI) with the production schema. [path] defaults to in-memory.
Future<Database> openTestDb([String path = inMemoryDatabasePath]) async {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  return AppDatabase.open(path);
}

class TestRepos {
  TestRepos(this.db)
    : users = SqliteUserRepository(db),
      categories = SqliteCategoryRepository(db),
      expenses = SqliteExpenseRepository(db),
      finance = SqliteFinanceRepository(db),
      audit = SqliteAuditRepository(db),
      settings = SqliteSettingsRepository(db) {
    service = FinanceService(expenses: expenses, finance: finance);
  }

  final Database db;
  final SqliteUserRepository users;
  final SqliteCategoryRepository categories;
  final SqliteExpenseRepository expenses;
  final SqliteFinanceRepository finance;
  final SqliteAuditRepository audit;
  final SqliteSettingsRepository settings;
  late final FinanceService service;

  /// Creates an admin and an employee with distinct PINs.
  Future<(AppUser admin, AppUser employee)> seedUsers() async {
    final admin = await users.createUser(
      name: 'المدير',
      role: UserRole.admin,
      pin: '1234',
    );
    final employee = await users.createUser(
      name: 'موظف',
      role: UserRole.employee,
      pin: '5678',
    );
    return (admin, employee);
  }
}

Future<void> initPrefsForTests() async {
  SharedPreferences.setMockInitialValues({});
}
