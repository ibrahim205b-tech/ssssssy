import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'package:alhajji_expenses/data/database.dart';

import '../support/test_db.dart';

void main() {
  late Database db;

  setUp(() async {
    db = await openTestDb();
  });

  tearDown(() async {
    await db.close();
  });

  test('creates every required table', () async {
    final rows = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    );
    final tables = rows.map((r) => r['name']).toSet();
    for (final t in AppDatabase.requiredTables) {
      expect(tables, contains(t), reason: 'missing table $t');
    }
  });

  test('seeds the six default categories in order', () async {
    final rows = await db.query('expense_categories', orderBy: 'sort_order');
    expect(rows.map((r) => r['name']).toList(), [
      'يوميات العمال',
      'صمون حجري',
      'صمون كهربائي',
      'غاز',
      'لحم',
      'دجاج',
    ]);
    expect(rows.every((r) => r['is_active'] == 1), isTrue);
  });

  test('integrity check passes on a fresh database', () async {
    expect(await AppDatabase.isIntact(db), isTrue);
  });

  test('foreign keys are enforced', () async {
    expect(
      () => db.insert('expenses', {
        'transaction_id': 'X',
        'title': 'x',
        'amount_iqd': 1,
        'business_date': '2026-12-20',
        'registered_by': 999,
        'created_at': 0,
      }),
      throwsA(isA<DatabaseException>()),
    );
  });

  test('CHECK constraints reject zero and negative amounts', () async {
    final repos = TestRepos(db);
    final (admin, _) = await repos.seedUsers();
    await expectLater(
      db.insert('expenses', {
        'transaction_id': 'Z',
        'title': 'bad',
        'amount_iqd': 0,
        'business_date': '2026-12-20',
        'registered_by': admin.id,
        'created_at': 0,
      }),
      throwsA(isA<DatabaseException>()),
    );
  });

  test('a validated copy of the database is accepted and a non-database file is rejected', () async {
    final dir = Directory.systemTemp.createTempSync('alhajji_db_test');
    addTearDown(() => dir.deleteSync(recursive: true));

    final good = p.join(dir.path, 'good.db');
    await db.execute('VACUUM INTO ?', [good]);
    expect(await AppDatabase.validateBackupFile(good), isTrue);

    final bad = p.join(dir.path, 'bad.db');
    File(bad).writeAsStringSync('not a database');
    expect(await AppDatabase.validateBackupFile(bad), isFalse);
    expect(
      await AppDatabase.validateBackupFile(p.join(dir.path, 'missing.db')),
      isFalse,
    );
  });
}
