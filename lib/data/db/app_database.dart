import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/category.dart';

/// Pengelola koneksi SQLite.
class AppDatabase {
  static const fileName = 'moneydaily.db';
  static const schemaVersion = 1;

  final DatabaseFactory _factory;
  final String? _overridePath;
  Database? _db;

  AppDatabase({DatabaseFactory? factory, String? path})
      : _factory = factory ?? databaseFactory,
        _overridePath = path;

  Future<Database> get db async => _db ??= await _open();

  Future<String> get path async =>
      _overridePath ?? p.join(await _factory.getDatabasesPath(), fileName);

  Future<Database> _open() async {
    return _factory.openDatabase(
      await path,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          await createSchema(db);
          await seedDefaults(db);
        },
      ),
    );
  }

  static Future<void> createSchema(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        type TEXT NOT NULL CHECK (type IN ('income','expense')),
        icon TEXT NOT NULL DEFAULT 'other',
        is_fallback INTEGER NOT NULL DEFAULT 0,
        sort_order INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT NOT NULL CHECK (type IN ('income','expense')),
        amount INTEGER NOT NULL CHECK (amount > 0),
        category_id INTEGER NOT NULL REFERENCES categories(id),
        occurred_at INTEGER NOT NULL,
        method TEXT NOT NULL DEFAULT '',
        note TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute(
        'CREATE INDEX idx_tx_occurred ON transactions(occurred_at)');
    await db.execute(
        'CREATE INDEX idx_tx_category ON transactions(category_id)');
    await db.execute('''
      CREATE TABLE budgets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category_id INTEGER NOT NULL UNIQUE REFERENCES categories(id) ON DELETE CASCADE,
        amount INTEGER NOT NULL CHECK (amount > 0)
      )
    ''');
    await db.execute('''
      CREATE TABLE settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  static Future<void> seedDefaults(DatabaseExecutor db) async {
    for (final c in DefaultCategories.all()) {
      await db.insert('categories', c.toMap());
    }
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
