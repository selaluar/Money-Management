import 'package:sqflite/sqflite.dart';

import '../db/app_database.dart';
import '../models/category.dart';
import '../models/recurring_expense.dart';
import '../models/savings.dart';
import '../models/transaction.dart';

/// Filter untuk kueri transaksi.
class TxQuery {
  final int? startEpoch; // inklusif
  final int? endEpoch; // eksklusif
  final TxType? type;
  final Set<int>? categoryIds;
  final String? search;
  final int? limit;

  const TxQuery({
    this.startEpoch,
    this.endEpoch,
    this.type,
    this.categoryIds,
    this.search,
    this.limit,
  });
}

class TransactionRepository {
  final AppDatabase _app;
  TransactionRepository(this._app);

  static const _select = '''
    SELECT t.*, c.name AS category_name, c.icon AS category_icon
    FROM transactions t
    LEFT JOIN categories c ON c.id = t.category_id
  ''';

  Future<int> insert(TransactionModel tx) async {
    _validate(tx);
    final db = await _app.db;
    final map = tx.toMap()..remove('id');
    return db.insert('transactions', map);
  }

  Future<void> update(TransactionModel tx) async {
    if (tx.id == null) throw ArgumentError('Transaksi belum tersimpan');
    _validate(tx);
    final db = await _app.db;
    final count = await db.update('transactions', tx.toMap(),
        where: 'id = ?', whereArgs: [tx.id]);
    if (count == 0) throw StateError('Transaksi tidak ditemukan');
  }

  Future<void> delete(int id) async {
    final db = await _app.db;
    await db.delete('transactions', where: 'id = ?', whereArgs: [id]);
  }

  Future<TransactionModel?> byId(int id) async {
    final db = await _app.db;
    final rows = await db.rawQuery('$_select WHERE t.id = ?', [id]);
    return rows.isEmpty ? null : TransactionModel.fromMap(rows.first);
  }

  Future<List<TransactionModel>> query(TxQuery q) async {
    final db = await _app.db;
    final where = <String>[];
    final args = <Object?>[];
    if (q.startEpoch != null) {
      where.add('t.occurred_at >= ?');
      args.add(q.startEpoch);
    }
    if (q.endEpoch != null) {
      where.add('t.occurred_at < ?');
      args.add(q.endEpoch);
    }
    if (q.type != null) {
      where.add('t.type = ?');
      args.add(q.type!.dbValue);
    }
    if (q.categoryIds != null && q.categoryIds!.isNotEmpty) {
      where.add(
          't.category_id IN (${List.filled(q.categoryIds!.length, '?').join(',')})');
      args.addAll(q.categoryIds!);
    }
    final s = q.search?.trim();
    if (s != null && s.isNotEmpty) {
      final digits = s.replaceAll(RegExp(r'[^0-9]'), '');
      final like = '%${s.replaceAll('%', r'\%').replaceAll('_', r'\_')}%';
      final parts = [
        "t.note LIKE ? ESCAPE '\\'",
        "c.name LIKE ? ESCAPE '\\'",
        "t.method LIKE ? ESCAPE '\\'",
      ];
      args.addAll([like, like, like]);
      if (digits.isNotEmpty && digits.length == s.replaceAll('.', '').length) {
        parts.add('CAST(t.amount AS TEXT) LIKE ?');
        args.add('%$digits%');
      }
      where.add('(${parts.join(' OR ')})');
    }
    final sql = StringBuffer(_select);
    if (where.isNotEmpty) sql.write(' WHERE ${where.join(' AND ')}');
    sql.write(' ORDER BY t.occurred_at DESC, t.id DESC');
    if (q.limit != null) sql.write(' LIMIT ${q.limit}');
    final rows = await db.rawQuery(sql.toString(), args);
    return rows.map(TransactionModel.fromMap).toList();
  }

  Future<List<TransactionModel>> recent(int limit) =>
      query(TxQuery(limit: limit));

  /// Total pemasukan & pengeluaran sepanjang waktu.
  Future<({int income, int expense})> lifetimeTotals() async {
    final db = await _app.db;
    final rows = await db.rawQuery('''
      SELECT
        COALESCE(SUM(CASE WHEN type = 'income' THEN amount END), 0) AS inc,
        COALESCE(SUM(CASE WHEN type = 'expense' THEN amount END), 0) AS exp
      FROM transactions
    ''');
    final r = rows.first;
    return (
      income: (r['inc'] as num).toInt(),
      expense: (r['exp'] as num).toInt()
    );
  }

  Future<int> count() async {
    final db = await _app.db;
    return Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM transactions')) ??
        0;
  }

  Future<int?> firstOccurredAt() async {
    final db = await _app.db;
    final rows =
        await db.rawQuery('SELECT MIN(occurred_at) AS m FROM transactions');
    return (rows.first['m'] as num?)?.toInt();
  }

  void _validate(TransactionModel tx) {
    if (tx.amount <= 0) {
      throw ArgumentError('Nominal harus lebih dari nol');
    }
  }
}

class CategoryRepository {
  final AppDatabase _app;
  CategoryRepository(this._app);

  Future<List<CategoryModel>> all({TxType? type}) async {
    final db = await _app.db;
    final rows = await db.query(
      'categories',
      where: type == null ? null : 'type = ?',
      whereArgs: type == null ? null : [type.dbValue],
      orderBy: 'type ASC, is_fallback ASC, sort_order ASC, id ASC',
    );
    return rows.map(CategoryModel.fromMap).toList();
  }

  Future<int> insert(CategoryModel c) async {
    final name = c.name.trim();
    if (name.isEmpty) throw ArgumentError('Nama kategori tidak boleh kosong');
    final db = await _app.db;
    await _ensureUnique(db, name, c.type, null);
    final maxOrder = Sqflite.firstIntValue(await db.rawQuery(
            'SELECT COALESCE(MAX(sort_order), 0) FROM categories WHERE type = ?',
            [c.type.dbValue])) ??
        0;
    final map = c.copyWith(name: name, sortOrder: maxOrder + 1).toMap()
      ..remove('id');
    return db.insert('categories', map);
  }

  Future<void> update(CategoryModel c) async {
    final name = c.name.trim();
    if (name.isEmpty) throw ArgumentError('Nama kategori tidak boleh kosong');
    final db = await _app.db;
    await _ensureUnique(db, name, c.type, c.id);
    await db.update('categories', {'name': name, 'icon': c.icon},
        where: 'id = ?', whereArgs: [c.id]);
  }

  /// Menghapus kategori. Transaksi di kategori tersebut dipindahkan ke
  /// kategori "lainnya" sesuai jenisnya. Mengembalikan jumlah transaksi
  /// yang dipindahkan.
  Future<int> delete(CategoryModel c) async {
    if (c.isFallback) {
      throw StateError('Kategori "${c.name}" tidak dapat dihapus');
    }
    final db = await _app.db;
    return db.transaction((txn) async {
      final fb = await txn.query('categories',
          where: 'type = ? AND is_fallback = 1',
          whereArgs: [c.type.dbValue],
          limit: 1);
      if (fb.isEmpty) throw StateError('Kategori cadangan tidak ditemukan');
      final fallbackId = fb.first['id'] as int;
      final moved = await txn.update(
          'transactions', {'category_id': fallbackId},
          where: 'category_id = ?', whereArgs: [c.id]);
      await txn.update('recurring_expenses', {'category_id': fallbackId},
          where: 'category_id = ?', whereArgs: [c.id]);
      await txn.delete('budgets', where: 'category_id = ?', whereArgs: [c.id]);
      await txn.delete('categories', where: 'id = ?', whereArgs: [c.id]);
      return moved;
    });
  }

  Future<int> usageCount(int categoryId) async {
    final db = await _app.db;
    return Sqflite.firstIntValue(await db.rawQuery(
            'SELECT COUNT(*) FROM transactions WHERE category_id = ?',
            [categoryId])) ??
        0;
  }

  Future<void> _ensureUnique(
      DatabaseExecutor db, String name, TxType type, int? exceptId) async {
    final rows = await db.rawQuery(
      'SELECT id FROM categories WHERE LOWER(name) = LOWER(?) AND type = ?'
      '${exceptId != null ? ' AND id != ?' : ''}',
      [name, type.dbValue, ?exceptId],
    );
    if (rows.isNotEmpty) {
      throw StateError('Kategori "$name" sudah ada');
    }
  }
}

class BudgetModel {
  final int? id;
  final int categoryId;
  final int amount;
  final String? categoryName;
  final String? categoryIcon;

  const BudgetModel({
    this.id,
    required this.categoryId,
    required this.amount,
    this.categoryName,
    this.categoryIcon,
  });

  factory BudgetModel.fromMap(Map<String, Object?> m) => BudgetModel(
        id: m['id'] as int?,
        categoryId: (m['category_id'] as num).toInt(),
        amount: (m['amount'] as num).toInt(),
        categoryName: m['category_name'] as String?,
        categoryIcon: m['category_icon'] as String?,
      );
}

class BudgetRepository {
  final AppDatabase _app;
  BudgetRepository(this._app);

  Future<List<BudgetModel>> all() async {
    final db = await _app.db;
    final rows = await db.rawQuery('''
      SELECT b.*, c.name AS category_name, c.icon AS category_icon
      FROM budgets b JOIN categories c ON c.id = b.category_id
      ORDER BY c.sort_order, c.id
    ''');
    return rows.map(BudgetModel.fromMap).toList();
  }

  Future<void> upsert(int categoryId, int amount) async {
    if (amount <= 0) throw ArgumentError('Anggaran harus lebih dari nol');
    final db = await _app.db;
    await db.insert('budgets', {'category_id': categoryId, 'amount': amount},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> delete(int categoryId) async {
    final db = await _app.db;
    await db
        .delete('budgets', where: 'category_id = ?', whereArgs: [categoryId]);
  }
}

class SettingsRepository {
  final AppDatabase _app;
  SettingsRepository(this._app);

  Future<Map<String, String>> all() async {
    final db = await _app.db;
    final rows = await db.query('settings');
    return {for (final r in rows) r['key'] as String: r['value'] as String};
  }

  Future<void> set(String key, String? value) async {
    final db = await _app.db;
    if (value == null) {
      await db.delete('settings', where: 'key = ?', whereArgs: [key]);
    } else {
      await db.insert('settings', {'key': key, 'value': value},
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  Future<void> setMany(Map<String, String?> values) async {
    final db = await _app.db;
    await db.transaction((txn) async {
      for (final e in values.entries) {
        if (e.value == null) {
          await txn.delete('settings', where: 'key = ?', whereArgs: [e.key]);
        } else {
          await txn.insert('settings', {'key': e.key, 'value': e.value},
              conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
    });
  }
}

class SavingsRepository {
  final AppDatabase _app;
  SavingsRepository(this._app);

  Future<List<SavingsAccountModel>> allAccounts() async {
    final db = await _app.db;
    final rows = await db.rawQuery('''
      SELECT a.*,
        COALESCE(SUM(CASE WHEN e.kind = 'deposit' THEN e.amount
                          WHEN e.kind = 'withdraw' THEN -e.amount
                          ELSE 0 END), 0) AS balance,
        COUNT(e.id) AS entry_count
      FROM savings_accounts a
      LEFT JOIN savings_entries e ON e.account_id = a.id
      GROUP BY a.id
      ORDER BY a.created_at ASC, a.id ASC
    ''');
    return rows.map(SavingsAccountModel.fromMap).toList();
  }

  Future<int> insertAccount({
    required String name,
    String bankOrPlace = '',
    int targetAmount = 0,
    String icon = 'savings',
    int initialDeposit = 0,
    int? occurredAt,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('Nama rekening tabungan tidak boleh kosong');
    }
    if (targetAmount < 0) {
      throw ArgumentError('Target tabungan tidak boleh negatif');
    }
    if (initialDeposit < 0) {
      throw ArgumentError('Saldo awal tabungan tidak boleh negatif');
    }
    final db = await _app.db;
    final now = DateTime.now().millisecondsSinceEpoch;
    return db.transaction((txn) async {
      final accId = await txn.insert('savings_accounts', {
        'name': cleanName,
        'bank_or_place': bankOrPlace.trim(),
        'target_amount': targetAmount,
        'icon': icon,
        'created_at': now,
        'updated_at': now,
      });
      if (initialDeposit > 0) {
        await txn.insert('savings_entries', {
          'account_id': accId,
          'kind': SavingsEntryKind.deposit.dbValue,
          'amount': initialDeposit,
          'occurred_at': occurredAt ?? now,
          'note': 'Saldo awal tabungan',
          'created_at': now,
        });
      }
      return accId;
    });
  }

  Future<void> updateAccount(SavingsAccountModel acc) async {
    final cleanName = acc.name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('Nama rekening tabungan tidak boleh kosong');
    }
    if (acc.targetAmount < 0) {
      throw ArgumentError('Target tabungan tidak boleh negatif');
    }
    final db = await _app.db;
    await db.update(
      'savings_accounts',
      {
        'name': cleanName,
        'bank_or_place': acc.bankOrPlace.trim(),
        'target_amount': acc.targetAmount,
        'icon': acc.icon,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [acc.id],
    );
  }

  Future<void> deleteAccount(int id) async {
    final db = await _app.db;
    await db.delete('savings_accounts', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<SavingsEntryModel>> entriesOf(int accountId) async {
    final db = await _app.db;
    final rows = await db.query(
      'savings_entries',
      where: 'account_id = ?',
      whereArgs: [accountId],
      orderBy: 'occurred_at DESC, id DESC',
    );
    return rows.map(SavingsEntryModel.fromMap).toList();
  }

  Future<int> accountBalance(int accountId) async {
    final db = await _app.db;
    final rows = await db.rawQuery('''
      SELECT COALESCE(SUM(CASE WHEN kind = 'deposit' THEN amount
                               WHEN kind = 'withdraw' THEN -amount
                               ELSE 0 END), 0) AS bal
      FROM savings_entries
      WHERE account_id = ?
    ''', [accountId]);
    return (rows.first['bal'] as num).toInt();
  }

  Future<int> addEntry({
    required int accountId,
    required SavingsEntryKind kind,
    required int amount,
    required int occurredAt,
    String note = '',
  }) async {
    if (amount <= 0) {
      throw ArgumentError('Nominal harus lebih dari nol');
    }
    if (kind == SavingsEntryKind.withdraw) {
      final bal = await accountBalance(accountId);
      if (amount > bal) {
        throw StateError('Saldo tabungan tidak mencukupi untuk penarikan ini');
      }
    }
    final db = await _app.db;
    final now = DateTime.now().millisecondsSinceEpoch;
    return db.insert('savings_entries', {
      'account_id': accountId,
      'kind': kind.dbValue,
      'amount': amount,
      'occurred_at': occurredAt,
      'note': note.trim(),
      'created_at': now,
    });
  }

  Future<void> deleteEntry(int entryId) async {
    final db = await _app.db;
    await db.delete('savings_entries', where: 'id = ?', whereArgs: [entryId]);
  }
}

class RecurringExpenseRepository {
  final AppDatabase _app;
  RecurringExpenseRepository(this._app);

  Future<List<RecurringExpenseModel>> all() async {
    final db = await _app.db;
    final rows = await db.rawQuery('''
      SELECT r.*, c.name AS category_name, c.icon AS category_icon
      FROM recurring_expenses r
      LEFT JOIN categories c ON c.id = r.category_id
      ORDER BY r.is_active DESC, r.due_day ASC, r.id ASC
    ''');
    return rows.map(RecurringExpenseModel.fromMap).toList();
  }

  Future<int> insert({
    required String name,
    required int amount,
    required int categoryId,
    required int dueDay,
    required String method,
    String note = '',
  }) async {
    final clean = name.trim();
    if (clean.isEmpty) {
      throw ArgumentError('Nama pengeluaran rutin tidak boleh kosong');
    }
    if (amount <= 0) throw ArgumentError('Nominal harus lebih dari nol');
    if (dueDay < 1 || dueDay > 31) {
      throw ArgumentError('Tanggal jatuh tempo harus antara 1 sampai 31');
    }
    final db = await _app.db;
    final now = DateTime.now().millisecondsSinceEpoch;
    return db.insert('recurring_expenses', {
      'name': clean,
      'amount': amount,
      'category_id': categoryId,
      'due_day': dueDay,
      'method': method,
      'note': note.trim(),
      'is_active': 1,
      'last_paid_month': '',
      'created_at': now,
      'updated_at': now,
    });
  }

  Future<void> update(RecurringExpenseModel item) async {
    final clean = item.name.trim();
    if (clean.isEmpty) {
      throw ArgumentError('Nama pengeluaran rutin tidak boleh kosong');
    }
    if (item.amount <= 0) throw ArgumentError('Nominal harus lebih dari nol');
    if (item.dueDay < 1 || item.dueDay > 31) {
      throw ArgumentError('Tanggal jatuh tempo harus antara 1 sampai 31');
    }
    final db = await _app.db;
    await db.update(
      'recurring_expenses',
      {
        'name': clean,
        'amount': item.amount,
        'category_id': item.categoryId,
        'due_day': item.dueDay,
        'method': item.method,
        'note': item.note.trim(),
        'is_active': item.isActive ? 1 : 0,
        'last_paid_month': item.lastPaidMonth,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [item.id],
    );
  }

  Future<void> markPaidMonth(int id, String monthKey) async {
    final db = await _app.db;
    await db.update(
      'recurring_expenses',
      {
        'last_paid_month': monthKey,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> delete(int id) async {
    final db = await _app.db;
    await db.delete('recurring_expenses', where: 'id = ?', whereArgs: [id]);
  }
}
