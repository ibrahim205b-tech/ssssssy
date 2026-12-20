import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Owns the SQLite schema. Bump [schemaVersion] and add a branch in [_onUpgrade] for every change.
class AppDatabase {
  AppDatabase._();

  static const int schemaVersion = 1;
  static const String fileName = 'alhajji_expenses.db';

  static const List<String> requiredTables = [
    'users',
    'expense_categories',
    'expenses',
    'daily_sales',
    'daily_closings',
    'audit_logs',
    'app_settings',
  ];

  /// Default categories required by the specification. Seeded only on first creation.
  static const List<(String, String)> defaultCategories = [
    ('يوميات العمال', 'workers'),
    ('صمون حجري', 'stone_oven'),
    ('صمون كهربائي', 'electric_oven'),
    ('غاز', 'gas'),
    ('لحم', 'meat'),
    ('دجاج', 'chicken'),
  ];

  static Future<String> defaultPath() async {
    final dir = await getDatabasesPath();
    return p.join(dir, fileName);
  }

  static Future<Database> open(String path) {
    return openDatabase(
      path,
      version: schemaVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        for (final statement in _schemaV1) {
          await db.execute(statement);
        }
        final now = DateTime.now().toUtc().millisecondsSinceEpoch;
        var order = 0;
        for (final (name, icon) in defaultCategories) {
          await db.insert('expense_categories', {
            'name': name,
            'icon_key': icon,
            'is_active': 1,
            'sort_order': order++,
            'created_at': now,
          });
        }
      },
      onUpgrade: _onUpgrade,
    );
  }

  static Future<void> _onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    // Future migrations go here, applied in order:
    // if (oldVersion < 2) { ... }
  }

  /// Runs SQLite's integrity check. Returns true only when the file is intact.
  static Future<bool> isIntact(Database db) async {
    final rows = await db.rawQuery('PRAGMA integrity_check');
    return rows.length == 1 && rows.first.values.first == 'ok';
  }

  /// Checks that [path] is a valid Al Hajji database before it is used for a restore.
  static Future<bool> validateBackupFile(String path) async {
    if (!await File(path).exists()) return false;
    Database? db;
    try {
      db = await openDatabase(path, readOnly: true);
      if (!await isIntact(db)) return false;
      final tables = (await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      )).map((row) => row['name'] as String).toSet();
      return requiredTables.every(tables.contains);
    } catch (_) {
      return false;
    } finally {
      await db?.close();
    }
  }

  static const List<String> _schemaV1 = [
    '''
    CREATE TABLE users (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL CHECK (length(trim(name)) > 0),
      role TEXT NOT NULL CHECK (role IN ('admin', 'employee')),
      pin_hash TEXT NOT NULL,
      pin_salt TEXT NOT NULL,
      is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
      created_at INTEGER NOT NULL
    )
    ''',
    '''
    CREATE TABLE expense_categories (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL UNIQUE CHECK (length(trim(name)) > 0),
      icon_key TEXT NOT NULL,
      is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
      sort_order INTEGER NOT NULL DEFAULT 0,
      created_at INTEGER NOT NULL
    )
    ''',
    '''
    CREATE TABLE expenses (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      transaction_id TEXT NOT NULL UNIQUE,
      request_id TEXT UNIQUE,
      category_id INTEGER REFERENCES expense_categories(id) ON DELETE RESTRICT,
      title TEXT NOT NULL CHECK (length(trim(title)) > 0),
      amount_iqd INTEGER NOT NULL CHECK (amount_iqd > 0),
      business_date TEXT NOT NULL CHECK (length(business_date) = 10),
      notes TEXT,
      status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'cancelled')),
      is_custom INTEGER NOT NULL DEFAULT 0 CHECK (is_custom IN (0, 1)),
      registered_by INTEGER NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
      created_at INTEGER NOT NULL,
      updated_at INTEGER,
      cancelled_at INTEGER,
      cancel_reason TEXT
    )
    ''',
    'CREATE INDEX idx_expenses_business_date ON expenses(business_date)',
    'CREATE INDEX idx_expenses_category ON expenses(category_id)',
    'CREATE INDEX idx_expenses_status_date ON expenses(status, business_date)',
    '''
    CREATE TABLE daily_sales (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      business_date TEXT NOT NULL UNIQUE CHECK (length(business_date) = 10),
      sales_iqd INTEGER NOT NULL CHECK (sales_iqd >= 0),
      updated_at INTEGER NOT NULL,
      updated_by INTEGER REFERENCES users(id) ON DELETE RESTRICT
    )
    ''',
    '''
    CREATE TABLE daily_closings (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      business_date TEXT NOT NULL UNIQUE CHECK (length(business_date) = 10),
      locked_at INTEGER NOT NULL,
      locked_by INTEGER NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
      sales_snapshot_iqd INTEGER NOT NULL,
      expenses_snapshot_iqd INTEGER NOT NULL
    )
    ''',
    '''
    CREATE TABLE audit_logs (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      action TEXT NOT NULL,
      entity TEXT NOT NULL,
      entity_id TEXT NOT NULL,
      user_id INTEGER REFERENCES users(id) ON DELETE RESTRICT,
      created_at INTEGER NOT NULL,
      details TEXT NOT NULL DEFAULT '{}'
    )
    ''',
    'CREATE INDEX idx_audit_entity ON audit_logs(entity, entity_id)',
    '''
    CREATE TABLE app_settings (
      key TEXT PRIMARY KEY,
      value TEXT NOT NULL
    )
    ''',
  ];
}
