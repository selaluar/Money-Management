import 'package:sqflite/sqflite.dart';

import '../db/app_database.dart';
import '../models/category.dart';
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
