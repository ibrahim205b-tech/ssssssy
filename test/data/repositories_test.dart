import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:alhajji_expenses/core/app_exception.dart';
import 'package:alhajji_expenses/data/database.dart';
import 'package:alhajji_expenses/core/baghdad_time.dart';
import 'package:alhajji_expenses/domain/entities.dart';
import 'package:alhajji_expenses/domain/expense_summary.dart';
import 'package:sqflite/sqflite.dart';

import '../support/test_db.dart';

void main() {
  late Database db;
  late TestRepos repos;
  late AppUser admin;
  late AppUser employee;

  // A fixed Baghdad business day: 14:00 local = 11:00 UTC.
  final noonBaghdad = DateTime.utc(2026, 12, 20, 11);
  const day = '2026-12-20';

  setUp(() async {
    db = await openTestDb();
    repos = TestRepos(db);
    (admin, employee) = await repos.seedUsers();
  });

  tearDown(() async {
    await db.close();
  });

  Future<int> categoryIdByName(String name) async {
    final rows = await db.query(
      'expense_categories',
      where: 'name = ?',
      whereArgs: [name],
    );
    return rows.first['id'] as int;
  }

  group('expense registration (offline, local database only)', () {
    test(
      'registers an expense with an automatic Baghdad date and transaction ID',
      () async {
        final saved = await repos.service.registerExpense(
          actor: employee,
          requestId: 'req-1',
          title: 'غاز',
          amountIqd: 45000,
          categoryId: await categoryIdByName('غاز'),
          nowUtc: noonBaghdad,
        );
        expect(saved.businessDate, day);
        expect(saved.amountIqd, 45000);
        expect(saved.registeredBy, employee.id);
        expect(saved.registeredByName, 'موظف');
        expect(saved.transactionId, startsWith('HJ-20261220-'));
        expect(saved.createdAt, noonBaghdad);
        expect(saved.isActive, isTrue);
      },
    );

    test('a repeated submission with the same request id does not create a duplicate', () async {
      final first = await repos.service.registerExpense(
        actor: employee,
        requestId: 'dup',
        title: 'لحم',
        amountIqd: 9000,
        nowUtc: noonBaghdad,
      );
      final second = await repos.service.registerExpense(
        actor: employee,
        requestId: 'dup',
        title: 'لحم',
        amountIqd: 9000,
        nowUtc: noonBaghdad,
      );
      expect(second.id, first.id);
      final all = await repos.expenses.query(
        const ExpenseQuery(fromKey: day, toKey: day),
      );
      expect(all.length, 1);
    });

    test('rejects empty names and non-positive amounts', () async {
      await expectLater(
        repos.service.registerExpense(
          actor: employee,
          requestId: 'a',
          title: '  ',
          amountIqd: 100,
          nowUtc: noonBaghdad,
        ),
        throwsA(isA<AppException>()),
      );
      await expectLater(
        repos.service.registerExpense(
          actor: employee,
          requestId: 'b',
          title: 'x',
          amountIqd: 0,
          nowUtc: noonBaghdad,
        ),
        throwsA(isA<AppException>()),
      );
    });

    test('registering many expenses yields unique transaction IDs and correct totals', () async {
      for (var i = 0; i < 30; i++) {
        await repos.service.registerExpense(
          actor: employee,
          requestId: 'multi-$i',
          title: 'صرف $i',
          amountIqd: 1000 * (i + 1),
          nowUtc: noonBaghdad,
        );
      }
      final list = await repos.expenses.query(
        const ExpenseQuery(fromKey: day, toKey: day),
      );
      expect(list.length, 30);
      expect(list.map((e) => e.transactionId).toSet().length, 30);
      final summary = ExpenseSummary.from(list);
      expect(summary.totalIqd, 1000 * (30 * 31) ~/ 2);
      expect(summary.highest!.amountIqd, 30000);
    });

    test('a disabled category cannot receive new expenses', () async {
      final id = await categoryIdByName('دجاج');
      await repos.categories.setActive(id: id, active: false);
      await expectLater(
        repos.service.registerExpense(
          actor: employee,
          requestId: 'c',
          title: 'دجاج',
          amountIqd: 500,
          categoryId: id,
          nowUtc: noonBaghdad,
        ),
        throwsA(isA<AppException>()),
      );
    });

    test(
      'custom expenses appear in totals alongside category expenses',
      () async {
        await repos.service.registerExpense(
          actor: employee,
          requestId: 'cat',
          title: 'غاز',
          amountIqd: 1000,
          nowUtc: noonBaghdad,
        );
        await repos.service.registerExpense(
          actor: employee,
          requestId: 'cus',
          title: 'تصليح مكيف',
          amountIqd: 4000,
          isCustom: true,
          nowUtc: noonBaghdad,
        );
        final list = await repos.expenses.query(
          const ExpenseQuery(fromKey: day, toKey: day),
        );
        expect(ExpenseSummary.from(list).totalIqd, 5000);
        expect(list.any((e) => e.isCustom && e.title == 'تصليح مكيف'), isTrue);
      },
    );
  });

  group('editing, cancelling and auditing', () {
    test('an admin edits an expense and the audit log keeps the old and new values', () async {
      final saved = await repos.service.registerExpense(
        actor: employee,
        requestId: 'e1',
        title: 'لحم',
        amountIqd: 9000,
        nowUtc: noonBaghdad,
      );
      final updated = await repos.service.updateExpense(
        actor: admin,
        id: saved.id,
        title: 'لحم',
        amountIqd: 9500,
        categoryId: saved.categoryId,
        notes: 'تصحيح',
        nowUtc: noonBaghdad.add(const Duration(hours: 1)),
      );
      expect(updated.amountIqd, 9500);
      expect(
        updated.createdAt,
        noonBaghdad,
        reason: 'original timestamp must be preserved',
      );
      expect(updated.updatedAt, isNotNull);

      final audit = await repos.audit.forEntity('expense', '${saved.id}');
      final edit = audit.firstWhere((a) => a.action == 'expense_updated');
      expect(edit.details, contains('"old":9000'));
      expect(edit.details, contains('"new":9500'));
      expect(edit.userName, 'المدير');
    });

    test('an employee cannot edit or cancel expenses', () async {
      final saved = await repos.service.registerExpense(
        actor: employee,
        requestId: 'e2',
        title: 'غاز',
        amountIqd: 100,
        nowUtc: noonBaghdad,
      );
      await expectLater(
        repos.service.updateExpense(
          actor: employee,
          id: saved.id,
          title: 'غاز',
          amountIqd: 200,
          categoryId: null,
          notes: null,
        ),
        throwsA(isA<AppException>()),
      );
      await expectLater(
        repos.service.cancelExpense(
          actor: employee,
          id: saved.id,
          reason: 'خطأ',
        ),
        throwsA(isA<AppException>()),
      );
    });

    test('cancellation is soft: the row stays, is excluded from totals, and needs a reason', () async {
      final saved = await repos.service.registerExpense(
        actor: employee,
        requestId: 'x1',
        title: 'غاز',
        amountIqd: 7000,
        nowUtc: noonBaghdad,
      );
      await expectLater(
        repos.service.cancelExpense(actor: admin, id: saved.id, reason: '   '),
        throwsA(isA<AppException>()),
      );
      final cancelled = await repos.service.cancelExpense(
        actor: admin,
        id: saved.id,
        reason: 'مكرر',
      );
      expect(cancelled.isActive, isFalse);
      expect(cancelled.cancelReason, 'مكرر');

      final active = await repos.expenses.query(
        const ExpenseQuery(fromKey: day, toKey: day),
      );
      expect(active, isEmpty);
      final withCancelled = await repos.expenses.query(
        const ExpenseQuery(fromKey: day, toKey: day, includeCancelled: true),
      );
      expect(withCancelled.single.isActive, isFalse);
      expect(ExpenseSummary.from(withCancelled).totalIqd, 0);

      await expectLater(
        repos.service.updateExpense(
          actor: admin,
          id: saved.id,
          title: 'x',
          amountIqd: 5,
          categoryId: null,
          notes: null,
        ),
        throwsA(isA<AppException>()),
        reason: 'cancelled expenses cannot be edited',
      );
    });

    test(
      'search and amount filters work on title, notes and transaction id',
      () async {
        await repos.service.registerExpense(
          actor: employee,
          requestId: 's1',
          title: 'صمون حجري',
          amountIqd: 3000,
          notes: 'طلب صباحي',
          nowUtc: noonBaghdad,
        );
        await repos.service.registerExpense(
          actor: employee,
          requestId: 's2',
          title: 'غاز',
          amountIqd: 50000,
          nowUtc: noonBaghdad,
        );

        final byName = await repos.expenses.query(
          const ExpenseQuery(fromKey: day, toKey: day, search: 'صمون'),
        );
        expect(byName.single.title, 'صمون حجري');

        final byNotes = await repos.expenses.query(
          const ExpenseQuery(fromKey: day, toKey: day, search: 'صباحي'),
        );
        expect(byNotes.single.title, 'صمون حجري');

        final byAmount = await repos.expenses.query(
          const ExpenseQuery(fromKey: day, toKey: day, minAmount: 10000),
        );
        expect(byAmount.single.title, 'غاز');
      },
    );
  });

  group('daily sales, locking and balance', () {
    test('sales can be saved and updated, and changes are audited', () async {
      await repos.service.saveSales(
        actor: admin,
        businessDate: day,
        salesIqd: 500000,
        nowUtc: noonBaghdad,
      );
      await repos.service.saveSales(
        actor: admin,
        businessDate: day,
        salesIqd: 520000,
        nowUtc: noonBaghdad,
      );
      final sales = await repos.finance.salesFor(day);
      expect(sales!.salesIqd, 520000);
      final audit = await repos.audit.forEntity('daily_sales', day);
      expect(
        audit.map((a) => a.action),
        containsAll(['sales_created', 'sales_updated']),
      );
    });

    test('estimated remaining balance = sales - expenses', () async {
      await repos.service.saveSales(
        actor: admin,
        businessDate: day,
        salesIqd: 800000,
        nowUtc: noonBaghdad,
      );
      await repos.service.registerExpense(
        actor: employee,
        requestId: 'b1',
        title: 'لحم',
        amountIqd: 300000,
        nowUtc: noonBaghdad,
      );
      await repos.service.registerExpense(
        actor: employee,
        requestId: 'b2',
        title: 'دجاج',
        amountIqd: 120000,
        nowUtc: noonBaghdad,
      );
      final list = await repos.expenses.query(
        const ExpenseQuery(fromKey: day, toKey: day),
      );
      final fin = DailyFinancials(
        salesIqd: (await repos.finance.salesFor(day))!.salesIqd,
        expensesIqd: ExpenseSummary.from(list).totalIqd,
      );
      expect(fin.estimatedRemainingIqd, 380000);
    });

    test('a locked day blocks employees but allows administrators, and the lock is audited', () async {
      await repos.service.saveSales(
        actor: admin,
        businessDate: day,
        salesIqd: 100000,
        nowUtc: noonBaghdad,
      );
      await repos.service.lockDay(
        actor: admin,
        businessDate: day,
        nowUtc: noonBaghdad,
      );

      final closing = await repos.finance.closingFor(day);
      expect(closing, isNotNull);
      expect(closing!.salesSnapshotIqd, 100000);

      await expectLater(
        repos.service.registerExpense(
          actor: employee,
          requestId: 'lk',
          title: 'غاز',
          amountIqd: 10,
          nowUtc: noonBaghdad,
        ),
        throwsA(isA<AppException>()),
      );
      await expectLater(
        repos.service.saveSales(
          actor: employee,
          businessDate: day,
          salesIqd: 1,
          nowUtc: noonBaghdad,
        ),
        throwsA(isA<AppException>()),
      );

      // Administrator authorization is allowed and recorded.
      await repos.service.saveSales(
        actor: admin,
        businessDate: day,
        salesIqd: 110000,
        nowUtc: noonBaghdad,
      );
      final audit = await repos.audit.forEntity('daily_closing', day);
      expect(audit.single.action, 'day_locked');
    });

    test('only administrators can lock or unlock a day', () async {
      await expectLater(
        repos.service.lockDay(
          actor: employee,
          businessDate: day,
          nowUtc: noonBaghdad,
        ),
        throwsA(isA<AppException>()),
      );
      await repos.service.lockDay(
        actor: admin,
        businessDate: day,
        nowUtc: noonBaghdad,
      );
      await expectLater(
        repos.service.unlockDay(
          actor: employee,
          businessDate: day,
          nowUtc: noonBaghdad,
        ),
        throwsA(isA<AppException>()),
      );
      await repos.service.unlockDay(
        actor: admin,
        businessDate: day,
        nowUtc: noonBaghdad,
      );
      expect(await repos.finance.closingFor(day), isNull);
    });
  });

  group('users and PINs', () {
    test('authenticates by PIN and rejects unknown PINs', () async {
      expect((await repos.users.authenticateByPin('1234'))!.id, admin.id);
      expect((await repos.users.authenticateByPin('5678'))!.id, employee.id);
      expect(await repos.users.authenticateByPin('0000'), isNull);
    });

    test('two users cannot share a PIN', () async {
      await expectLater(
        repos.users.createUser(
          name: 'آخر',
          role: UserRole.employee,
          pin: '1234',
        ),
        throwsA(isA<AppException>()),
      );
    });

    test('the last active administrator cannot be disabled', () async {
      await expectLater(
        repos.users.setActive(userId: admin.id, active: false),
        throwsA(isA<AppException>()),
      );
    });

    test('a disabled user cannot sign in', () async {
      await repos.users.setActive(userId: employee.id, active: false);
      expect(await repos.users.authenticateByPin('5678'), isNull);
    });
  });

  group('categories', () {
    test('categories are disabled, never deleted, and renaming to a duplicate is refused', () async {
      final id = await categoryIdByName('غاز');
      await repos.categories.setActive(id: id, active: false);
      final all = await repos.categories.list(includeInactive: true);
      expect(all.any((c) => c.id == id && !c.isActive), isTrue);

      await expectLater(
        repos.categories.rename(id: await categoryIdByName('لحم'), name: 'غاز'),
        throwsA(isA<AppException>()),
      );
    });

    test('new categories are appended and can be used immediately', () async {
      final created = await repos.categories.create(
        name: 'تنظيف',
        iconKey: 'cleaning',
      );
      final active = await repos.categories.list();
      expect(active.last.id, created.id);
      await repos.service.registerExpense(
        actor: employee,
        requestId: 'cl',
        title: 'تنظيف',
        amountIqd: 2500,
        categoryId: created.id,
        nowUtc: noonBaghdad,
      );
    });
  });

  group('persistence across restarts', () {
    test('data survives closing and reopening the database file', () async {
      final dir = await Directory.systemTemp.createTemp('alhajji_restart');
      addTearDown(() => dir.delete(recursive: true));
      final path = '${dir.path}/restart.db';

      final first = await openTestDb(path);
      final r1 = TestRepos(first);
      final (a, e) = await r1.seedUsers();
      await r1.service.registerExpense(
        actor: e,
        requestId: 'p1',
        title: 'غاز',
        amountIqd: 12345,
        nowUtc: noonBaghdad,
      );
      await r1.service.saveSales(
        actor: a,
        businessDate: day,
        salesIqd: 99999,
        nowUtc: noonBaghdad,
      );
      await first.close();

      final second = await openTestDb(path);
      addTearDown(() => second.close());
      final r2 = TestRepos(second);
      final list = await r2.expenses.query(
        const ExpenseQuery(fromKey: day, toKey: day),
      );
      expect(list.single.amountIqd, 12345);
      expect((await r2.finance.salesFor(day))!.salesIqd, 99999);
      expect((await r2.users.authenticateByPin('1234'))!.isAdmin, isTrue);
      expect(await AppDatabase.isIntact(second), isTrue);
    });
  });

  test(
    'the audit trail records registration, edits and cancellation in order',
    () async {
      final saved = await repos.service.registerExpense(
        actor: employee,
        requestId: 'trail',
        title: 'لحم',
        amountIqd: 1000,
        nowUtc: noonBaghdad,
      );
      await repos.service.updateExpense(
        actor: admin,
        id: saved.id,
        title: 'لحم',
        amountIqd: 1200,
        categoryId: saved.categoryId,
        notes: null,
      );
      await repos.service.cancelExpense(
        actor: admin,
        id: saved.id,
        reason: 'خطأ إدخال',
      );
      final entries = await repos.audit.forEntity('expense', '${saved.id}');
      expect(entries.map((e) => e.action).toList(), [
        'expense_cancelled',
        'expense_updated',
        'expense_registered',
      ]);
    },
  );

  test('business day key for the test timestamp is correct', () {
    expect(BaghdadTime.businessDateOf(noonBaghdad), day);
  });
}
