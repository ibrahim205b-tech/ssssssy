import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../core/app_exception.dart';
import '../core/baghdad_time.dart';
import '../core/money.dart';
import '../core/pin_hasher.dart';
import '../core/transaction_id.dart';
import '../domain/entities.dart';
import '../domain/repositories.dart';

int _ms(DateTime utc) => utc.toUtc().millisecondsSinceEpoch;
DateTime _dt(Object? ms) =>
    DateTime.fromMillisecondsSinceEpoch(ms as int, isUtc: true);

Future<void> _audit(
  DatabaseExecutor txn, {
  required String action,
  required String entity,
  required String entityId,
  required int? userId,
  required DateTime nowUtc,
  Map<String, Object?> details = const {},
}) {
  return txn.insert('audit_logs', {
    'action': action,
    'entity': entity,
    'entity_id': entityId,
    'user_id': userId,
    'created_at': _ms(nowUtc),
    'details': jsonEncode(details),
  });
}

class SqliteUserRepository implements UserRepository {
  SqliteUserRepository(this._db);
  final Database _db;

  AppUser _map(Map<String, Object?> row) => AppUser(
    id: row['id'] as int,
    name: row['name'] as String,
    role: UserRole.fromDb(row['role'] as String),
    isActive: (row['is_active'] as int) == 1,
    createdAt: _dt(row['created_at']),
  );

  @override
  Future<bool> hasAnyUser() async {
    final rows = await _db.rawQuery('SELECT COUNT(*) AS c FROM users');
    return (rows.first['c'] as int) > 0;
  }

  @override
  Future<List<AppUser>> listUsers() async {
    final rows = await _db.query('users', orderBy: 'is_active DESC, id ASC');
    return rows.map(_map).toList();
  }

  @override
  Future<AppUser?> findById(int id) async {
    final rows = await _db.query(
      'users',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : _map(rows.first);
  }

  @override
  Future<AppUser?> authenticateByPin(String pin) async {
    if (!PinHasher.isValidPin(pin)) return null;
    final rows = await _db.query('users', where: 'is_active = 1');
    for (final row in rows) {
      final stored = PinHash(
        hash: row['pin_hash'] as String,
        salt: row['pin_salt'] as String,
      );
      if (PinHasher.verify(pin, stored)) return _map(row);
    }
    return null;
  }

  @override
  Future<AppUser> createUser({
    required String name,
    required UserRole role,
    required String pin,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw const AppException('الرجاء إدخال اسم المستخدم');
    }
    if (!PinHasher.isValidPin(pin)) {
      throw const AppException('الرمز يجب أن يكون من 4 إلى 6 أرقام');
    }
    if (await _pinInUse(pin)) {
      throw const AppException('هذا الرمز مستخدم من قبل مستخدم آخر');
    }

    final hashed = PinHasher.create(pin);
    final now = DateTime.now().toUtc();
    return _db.transaction((txn) async {
      final id = await txn.insert('users', {
        'name': cleanName,
        'role': role.dbValue,
        'pin_hash': hashed.hash,
        'pin_salt': hashed.salt,
        'is_active': 1,
        'created_at': _ms(now),
      });
      await _audit(
        txn,
        action: 'user_created',
        entity: 'user',
        entityId: '$id',
        userId: null,
        nowUtc: now,
        details: {'name': cleanName, 'role': role.dbValue},
      );
      return AppUser(
        id: id,
        name: cleanName,
        role: role,
        isActive: true,
        createdAt: now,
      );
    });
  }

  Future<bool> _pinInUse(String pin) async {
    final rows = await _db.query('users', where: 'is_active = 1');
    for (final row in rows) {
      final stored = PinHash(
        hash: row['pin_hash'] as String,
        salt: row['pin_salt'] as String,
      );
      if (PinHasher.verify(pin, stored)) return true;
    }
    return false;
  }

  @override
  Future<void> resetPin({required int userId, required String newPin}) async {
    if (!PinHasher.isValidPin(newPin)) {
      throw const AppException('الرمز يجب أن يكون من 4 إلى 6 أرقام');
    }
    if (await _pinInUse(newPin)) {
      throw const AppException('هذا الرمز مستخدم من قبل مستخدم آخر');
    }
    final hashed = PinHasher.create(newPin);
    final now = DateTime.now().toUtc();
    await _db.transaction((txn) async {
      await txn.update(
        'users',
        {'pin_hash': hashed.hash, 'pin_salt': hashed.salt},
        where: 'id = ?',
        whereArgs: [userId],
      );
      await _audit(
        txn,
        action: 'pin_changed',
        entity: 'user',
        entityId: '$userId',
        userId: userId,
        nowUtc: now,
      );
    });
  }

  @override
  Future<void> setActive({required int userId, required bool active}) async {
    final user = await findById(userId);
    if (user == null) throw const AppException('المستخدم غير موجود');
    if (!active && user.isAdmin && await countActiveAdmins() <= 1) {
      throw const AppException('لا يمكن تعطيل آخر مدير في النظام');
    }
    final now = DateTime.now().toUtc();
    await _db.transaction((txn) async {
      await txn.update(
        'users',
        {'is_active': active ? 1 : 0},
        where: 'id = ?',
        whereArgs: [userId],
      );
      await _audit(
        txn,
        action: active ? 'user_enabled' : 'user_disabled',
        entity: 'user',
        entityId: '$userId',
        userId: null,
        nowUtc: now,
      );
    });
  }

  @override
  Future<int> countActiveAdmins() async {
    final rows = await _db.rawQuery(
      "SELECT COUNT(*) AS c FROM users WHERE role = 'admin' AND is_active = 1",
    );
    return rows.first['c'] as int;
  }
}

class SqliteCategoryRepository implements CategoryRepository {
  SqliteCategoryRepository(this._db);
  final Database _db;

  ExpenseCategory _map(Map<String, Object?> row) => ExpenseCategory(
    id: row['id'] as int,
    name: row['name'] as String,
    iconKey: row['icon_key'] as String,
    isActive: (row['is_active'] as int) == 1,
    sortOrder: row['sort_order'] as int,
  );

  @override
  Future<List<ExpenseCategory>> list({bool includeInactive = false}) async {
    final rows = await _db.query(
      'expense_categories',
      where: includeInactive ? null : 'is_active = 1',
      orderBy: 'sort_order ASC, id ASC',
    );
    return rows.map(_map).toList();
  }

  @override
  Future<ExpenseCategory> create({
    required String name,
    required String iconKey,
  }) async {
    final clean = name.trim();
    if (clean.isEmpty) throw const AppException('الرجاء إدخال اسم الفئة');
    final now = DateTime.now().toUtc();
    try {
      return await _db.transaction((txn) async {
        final maxOrder =
            Sqflite.firstIntValue(
              await txn.rawQuery(
                'SELECT MAX(sort_order) FROM expense_categories',
              ),
            ) ??
            0;
        final id = await txn.insert('expense_categories', {
          'name': clean,
          'icon_key': iconKey,
          'is_active': 1,
          'sort_order': maxOrder + 1,
          'created_at': _ms(now),
        });
        await _audit(
          txn,
          action: 'category_created',
          entity: 'category',
          entityId: '$id',
          userId: null,
          nowUtc: now,
          details: {'name': clean},
        );
        return ExpenseCategory(
          id: id,
          name: clean,
          iconKey: iconKey,
          isActive: true,
          sortOrder: maxOrder + 1,
        );
      });
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) {
        throw const AppException('اسم الفئة موجود مسبقاً');
      }
      rethrow;
    }
  }

  @override
  Future<void> rename({required int id, required String name}) async {
    final clean = name.trim();
    if (clean.isEmpty) throw const AppException('الرجاء إدخال اسم الفئة');
    try {
      await _db.transaction((txn) async {
        await txn.update(
          'expense_categories',
          {'name': clean},
          where: 'id = ?',
          whereArgs: [id],
        );
        await _audit(
          txn,
          action: 'category_renamed',
          entity: 'category',
          entityId: '$id',
          userId: null,
          nowUtc: DateTime.now().toUtc(),
          details: {'name': clean},
        );
      });
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) {
        throw const AppException('اسم الفئة موجود مسبقاً');
      }
      rethrow;
    }
  }

  @override
  Future<void> setIcon({required int id, required String iconKey}) async {
    await _db.update(
      'expense_categories',
      {'icon_key': iconKey},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  @override
  Future<void> setActive({required int id, required bool active}) async {
    // Categories are disabled, never deleted, so historical expenses keep their category.
    await _db.transaction((txn) async {
      await txn.update(
        'expense_categories',
        {'is_active': active ? 1 : 0},
        where: 'id = ?',
        whereArgs: [id],
      );
      await _audit(
        txn,
        action: active ? 'category_enabled' : 'category_disabled',
        entity: 'category',
        entityId: '$id',
        userId: null,
        nowUtc: DateTime.now().toUtc(),
      );
    });
  }
}

class SqliteExpenseRepository implements ExpenseRepository {
  SqliteExpenseRepository(this._db);
  final Database _db;

  static const String _selectSql = '''
    SELECT e.*, c.name AS category_name, u.name AS user_name
    FROM expenses e
    LEFT JOIN expense_categories c ON c.id = e.category_id
    LEFT JOIN users u ON u.id = e.registered_by
  ''';

  Expense _map(Map<String, Object?> row) => Expense(
    id: row['id'] as int,
    transactionId: row['transaction_id'] as String,
    categoryId: row['category_id'] as int?,
    categoryName: row['category_name'] as String?,
    title: row['title'] as String,
    amountIqd: row['amount_iqd'] as int,
    businessDate: row['business_date'] as String,
    createdAt: _dt(row['created_at']),
    updatedAt: row['updated_at'] == null ? null : _dt(row['updated_at']),
    notes: row['notes'] as String?,
    registeredBy: row['registered_by'] as int,
    registeredByName: row['user_name'] as String?,
    status: ExpenseStatus.fromDb(row['status'] as String),
    cancelledAt: row['cancelled_at'] == null ? null : _dt(row['cancelled_at']),
    cancelReason: row['cancel_reason'] as String?,
    isCustom: (row['is_custom'] as int) == 1,
  );

  @override
  Future<Expense> register({
    required String requestId,
    required String title,
    required int amountIqd,
    required int registeredBy,
    required DateTime nowUtc,
    int? categoryId,
    String? notes,
    bool isCustom = false,
  }) async {
    final existing = await _db.query(
      'expenses',
      where: 'request_id = ?',
      whereArgs: [requestId],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      return (await findById(existing.first['id'] as int))!;
    }

    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) throw const AppException('الرجاء إدخال اسم الصرف');
    if (amountIqd <= 0) {
      throw const AppException('المبلغ يجب أن يكون أكبر من صفر');
    }
    if (amountIqd > Money.maxAmountIqd) {
      throw const AppException('المبلغ أكبر من الحد المسموح');
    }

    final businessDate = BaghdadTime.businessDateOf(nowUtc);
    final cleanNotes = (notes == null || notes.trim().isEmpty)
        ? null
        : notes.trim();

    for (var attempt = 0; attempt < 3; attempt++) {
      final transactionId = TransactionId.generate(nowUtc);
      try {
        final id = await _db.transaction((txn) async {
          if (categoryId != null) {
            final cat = await txn.query(
              'expense_categories',
              where: 'id = ? AND is_active = 1',
              whereArgs: [categoryId],
              limit: 1,
            );
            if (cat.isEmpty) throw const AppException('الفئة غير متاحة');
          }
          final newId = await txn.insert('expenses', {
            'transaction_id': transactionId,
            'request_id': requestId,
            'category_id': categoryId,
            'title': cleanTitle,
            'amount_iqd': amountIqd,
            'business_date': businessDate,
            'notes': cleanNotes,
            'status': 'active',
            'is_custom': isCustom ? 1 : 0,
            'registered_by': registeredBy,
            'created_at': _ms(nowUtc),
          });
          await _audit(
            txn,
            action: 'expense_registered',
            entity: 'expense',
            entityId: '$newId',
            userId: registeredBy,
            nowUtc: nowUtc,
            details: {
              'transaction_id': transactionId,
              'amount_iqd': amountIqd,
              'title': cleanTitle,
            },
          );
          return newId;
        });
        return (await findById(id))!;
      } on DatabaseException catch (e) {
        if (e.isUniqueConstraintError('request_id')) {
          final dup = await _db.query(
            'expenses',
            where: 'request_id = ?',
            whereArgs: [requestId],
            limit: 1,
          );
          return (await findById(dup.first['id'] as int))!;
        }
        if (e.isUniqueConstraintError('transaction_id') && attempt < 2) {
          continue;
        }
        rethrow;
      }
    }
    throw const AppException('تعذر إنشاء رقم العملية، حاول مرة أخرى');
  }

  @override
  Future<List<Expense>> query(ExpenseQuery query) async {
    final where = <String>['e.business_date >= ?', 'e.business_date <= ?'];
    final args = <Object?>[query.fromKey, query.toKey];
    if (!query.includeCancelled) where.add("e.status = 'active'");
    if (query.categoryId != null) {
      where.add('e.category_id = ?');
      args.add(query.categoryId);
    }
    final search = query.search?.trim();
    if (search != null && search.isNotEmpty) {
      where.add(
        "(e.title LIKE ? ESCAPE '\\' OR e.notes LIKE ? ESCAPE '\\' OR e.transaction_id LIKE ? ESCAPE '\\')",
      );
      final pattern =
          '%${search.replaceAll('%', r'\%').replaceAll('_', r'\_')}%';
      args.addAll([pattern, pattern, pattern]);
    }
    if (query.minAmount != null) {
      where.add('e.amount_iqd >= ?');
      args.add(query.minAmount);
    }
    if (query.maxAmount != null) {
      where.add('e.amount_iqd <= ?');
      args.add(query.maxAmount);
    }
    final rows = await _db.rawQuery(
      '$_selectSql WHERE ${where.join(' AND ')} ORDER BY e.created_at DESC, e.id DESC',
      args,
    );
    return rows.map(_map).toList();
  }

  @override
  Future<Expense?> findById(int id) async {
    final rows = await _db.rawQuery('$_selectSql WHERE e.id = ?', [id]);
    return rows.isEmpty ? null : _map(rows.first);
  }

  @override
  Future<Expense> update({
    required int id,
    required String title,
    required int amountIqd,
    required int? categoryId,
    required String? notes,
    required int userId,
    required DateTime nowUtc,
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) throw const AppException('الرجاء إدخال اسم الصرف');
    if (amountIqd <= 0) {
      throw const AppException('المبلغ يجب أن يكون أكبر من صفر');
    }
    if (amountIqd > Money.maxAmountIqd) {
      throw const AppException('المبلغ أكبر من الحد المسموح');
    }
    final cleanNotes = (notes == null || notes.trim().isEmpty)
        ? null
        : notes.trim();

    await _db.transaction((txn) async {
      final rows = await txn.rawQuery('$_selectSql WHERE e.id = ?', [id]);
      if (rows.isEmpty) throw const AppException('الصرفية غير موجودة');
      final before = _map(rows.first);
      if (!before.isActive) {
        throw const AppException('لا يمكن تعديل صرفية ملغاة');
      }
      if (categoryId != null) {
        final cat = await txn.query(
          'expense_categories',
          where: 'id = ? AND is_active = 1',
          whereArgs: [categoryId],
          limit: 1,
        );
        if (cat.isEmpty) throw const AppException('الفئة غير متاحة');
      }
      await txn.update(
        'expenses',
        {
          'title': cleanTitle,
          'amount_iqd': amountIqd,
          'category_id': categoryId,
          'notes': cleanNotes,
          'updated_at': _ms(nowUtc),
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      // Only the fields that actually changed go into the audit record.
      final changes = <String, Object?>{};
      if (before.title != cleanTitle) {
        changes['title'] = {'old': before.title, 'new': cleanTitle};
      }
      if (before.amountIqd != amountIqd) {
        changes['amount_iqd'] = {'old': before.amountIqd, 'new': amountIqd};
      }
      if (before.categoryId != categoryId) {
        changes['category_id'] = {'old': before.categoryId, 'new': categoryId};
      }
      if (before.notes != cleanNotes) {
        changes['notes'] = {'old': before.notes, 'new': cleanNotes};
      }
      await _audit(
        txn,
        action: 'expense_updated',
        entity: 'expense',
        entityId: '$id',
        userId: userId,
        nowUtc: nowUtc,
        details: {'transaction_id': before.transactionId, 'changes': changes},
      );
    });
    return (await findById(id))!;
  }

  @override
  Future<Expense> cancel({
    required int id,
    required String reason,
    required int userId,
    required DateTime nowUtc,
  }) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      throw const AppException('الرجاء كتابة سبب الإلغاء');
    }
    await _db.transaction((txn) async {
      final rows = await txn.rawQuery('$_selectSql WHERE e.id = ?', [id]);
      if (rows.isEmpty) throw const AppException('الصرفية غير موجودة');
      final before = _map(rows.first);
      if (!before.isActive) throw const AppException('الصرفية ملغاة مسبقاً');
      await txn.update(
        'expenses',
        {
          'status': 'cancelled',
          'cancelled_at': _ms(nowUtc),
          'cancel_reason': cleanReason,
          'updated_at': _ms(nowUtc),
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      await _audit(
        txn,
        action: 'expense_cancelled',
        entity: 'expense',
        entityId: '$id',
        userId: userId,
        nowUtc: nowUtc,
        details: {
          'transaction_id': before.transactionId,
          'amount_iqd': before.amountIqd,
          'reason': cleanReason,
        },
      );
    });
    return (await findById(id))!;
  }
}

class SqliteFinanceRepository implements FinanceRepository {
  SqliteFinanceRepository(this._db);
  final Database _db;

  DailySales _sales(Map<String, Object?> row) => DailySales(
    businessDate: row['business_date'] as String,
    salesIqd: row['sales_iqd'] as int,
    updatedAt: _dt(row['updated_at']),
  );

  @override
  Future<DailySales?> salesFor(String businessDate) async {
    final rows = await _db.query(
      'daily_sales',
      where: 'business_date = ?',
      whereArgs: [businessDate],
      limit: 1,
    );
    return rows.isEmpty ? null : _sales(rows.first);
  }

  @override
  Future<List<DailySales>> salesBetween(String fromKey, String toKey) async {
    final rows = await _db.query(
      'daily_sales',
      where: 'business_date >= ? AND business_date <= ?',
      whereArgs: [fromKey, toKey],
      orderBy: 'business_date',
    );
    return rows.map(_sales).toList();
  }

  @override
  Future<void> saveSales({
    required String businessDate,
    required int salesIqd,
    required int userId,
    required DateTime nowUtc,
  }) async {
    if (salesIqd < 0) {
      throw const AppException('المبيعات لا يمكن أن تكون سالبة');
    }
    if (salesIqd > Money.maxAmountIqd) {
      throw const AppException('المبلغ أكبر من الحد المسموح');
    }
    await _db.transaction((txn) async {
      final existing = await txn.query(
        'daily_sales',
        where: 'business_date = ?',
        whereArgs: [businessDate],
        limit: 1,
      );
      if (existing.isEmpty) {
        await txn.insert('daily_sales', {
          'business_date': businessDate,
          'sales_iqd': salesIqd,
          'updated_at': _ms(nowUtc),
          'updated_by': userId,
        });
        await _audit(
          txn,
          action: 'sales_created',
          entity: 'daily_sales',
          entityId: businessDate,
          userId: userId,
          nowUtc: nowUtc,
          details: {'sales_iqd': salesIqd},
        );
      } else {
        final oldValue = existing.first['sales_iqd'] as int;
        await txn.update(
          'daily_sales',
          {
            'sales_iqd': salesIqd,
            'updated_at': _ms(nowUtc),
            'updated_by': userId,
          },
          where: 'business_date = ?',
          whereArgs: [businessDate],
        );
        await _audit(
          txn,
          action: 'sales_updated',
          entity: 'daily_sales',
          entityId: businessDate,
          userId: userId,
          nowUtc: nowUtc,
          details: {'old': oldValue, 'new': salesIqd},
        );
      }
    });
  }

  @override
  Future<DailyClosing?> closingFor(String businessDate) async {
    final rows = await _db.query(
      'daily_closings',
      where: 'business_date = ?',
      whereArgs: [businessDate],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    return DailyClosing(
      businessDate: row['business_date'] as String,
      lockedAt: _dt(row['locked_at']),
      lockedBy: row['locked_by'] as int,
      salesSnapshotIqd: row['sales_snapshot_iqd'] as int,
      expensesSnapshotIqd: row['expenses_snapshot_iqd'] as int,
    );
  }

  @override
  Future<void> lockDay({
    required String businessDate,
    required int userId,
    required DateTime nowUtc,
    required int salesSnapshotIqd,
    required int expensesSnapshotIqd,
  }) async {
    await _db.transaction((txn) async {
      await txn.insert('daily_closings', {
        'business_date': businessDate,
        'locked_at': _ms(nowUtc),
        'locked_by': userId,
        'sales_snapshot_iqd': salesSnapshotIqd,
        'expenses_snapshot_iqd': expensesSnapshotIqd,
      });
      await _audit(
        txn,
        action: 'day_locked',
        entity: 'daily_closing',
        entityId: businessDate,
        userId: userId,
        nowUtc: nowUtc,
        details: {
          'sales_iqd': salesSnapshotIqd,
          'expenses_iqd': expensesSnapshotIqd,
        },
      );
    });
  }

  @override
  Future<void> unlockDay({
    required String businessDate,
    required int userId,
    required DateTime nowUtc,
  }) async {
    await _db.transaction((txn) async {
      await txn.delete(
        'daily_closings',
        where: 'business_date = ?',
        whereArgs: [businessDate],
      );
      await _audit(
        txn,
        action: 'day_unlocked',
        entity: 'daily_closing',
        entityId: businessDate,
        userId: userId,
        nowUtc: nowUtc,
      );
    });
  }
}

class SqliteAuditRepository implements AuditRepository {
  SqliteAuditRepository(this._db);
  final Database _db;

  static const String _sql = '''
    SELECT a.*, u.name AS user_name FROM audit_logs a
    LEFT JOIN users u ON u.id = a.user_id
  ''';

  AuditEntry _map(Map<String, Object?> row) => AuditEntry(
    id: row['id'] as int,
    action: row['action'] as String,
    entity: row['entity'] as String,
    entityId: row['entity_id'] as String,
    userId: row['user_id'] as int?,
    userName: row['user_name'] as String?,
    createdAt: _dt(row['created_at']),
    details: row['details'] as String,
  );

  @override
  Future<List<AuditEntry>> forEntity(String entity, String entityId) async {
    final rows = await _db.rawQuery(
      '$_sql WHERE a.entity = ? AND a.entity_id = ? ORDER BY a.id DESC',
      [entity, entityId],
    );
    return rows.map(_map).toList();
  }

  @override
  Future<List<AuditEntry>> recent({int limit = 100}) async {
    final rows = await _db.rawQuery('$_sql ORDER BY a.id DESC LIMIT ?', [
      limit,
    ]);
    return rows.map(_map).toList();
  }
}

class SqliteSettingsRepository implements SettingsRepository {
  SqliteSettingsRepository(this._db);
  final Database _db;

  @override
  Future<String?> get(String key) async {
    final rows = await _db.query(
      'app_settings',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  @override
  Future<void> set(String key, String value) async {
    await _db.insert('app_settings', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
