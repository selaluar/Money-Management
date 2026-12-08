import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../core/utils/formatters.dart';
import '../core/utils/wib_time.dart';
import '../data/db/app_database.dart';
import '../data/models/app_settings.dart';

class BackupResult {
  final int categories;
  final int transactions;
  final int budgets;
  const BackupResult({
    required this.categories,
    required this.transactions,
    required this.budgets,
  });
}

class BackupService {
  static const int formatVersion = 1;
  static const String appSignature = 'MoneyDaily';

  final AppDatabase _app;
  BackupService(this._app);

  /// Mengekspor seluruh data lokal menjadi string JSON terstruktur.
  Future<String> exportJson() async {
    final db = await _app.db;
    final categories = await db.query('categories', orderBy: 'id ASC');
    final transactions = await db.query('transactions', orderBy: 'id ASC');
    final budgets = await db.query('budgets', orderBy: 'id ASC');
    final settings = await db.query('settings');

    // Jangan ikutkan PIN/biometrik ke file backup agar pengguna tidak terkunci
    // saat memulihkan di perangkat baru.
    final filteredSettings = settings
        .where((r) =>
            r['key'] != SettingKeys.pinHash &&
            r['key'] != SettingKeys.pinSalt &&
            r['key'] != SettingKeys.biometricEnabled)
        .toList();

    final payload = {
      'app': appSignature,
      'version': formatVersion,
      'exported_at': WibTime.now().toIso8601String(),
      'categories': categories,
      'transactions': transactions,
      'budgets': budgets,
      'settings': filteredSettings,
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Menyimpan file backup JSON ke direktori sementara untuk dibagikan/disimpan.
  Future<File> writeBackupFile() async {
    final jsonStr = await exportJson();
    final dir = await getTemporaryDirectory();
    final name = 'MoneyDaily_Backup_${DateFmt.fileStamp(WibTime.now())}.json';
    final file = File(p.join(dir.path, name));
    await file.writeAsString(jsonStr, flush: true);
    return file;
  }

  /// Memvalidasi dan memulihkan seluruh data dari string JSON secara atomik.
  Future<BackupResult> restoreJson(String jsonString) async {
    final Object? decoded;
    try {
      decoded = jsonDecode(jsonString);
    } catch (_) {
      throw const FormatException('File backup tidak valid (bukan JSON).');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Format file backup tidak dikenali.');
    }
    if (decoded['app'] != appSignature) {
      throw const FormatException(
          'File ini bukan file backup resmi MoneyDaily.');
    }
    final version = decoded['version'];
    if (version is! int || version > formatVersion) {
      throw const FormatException(
          'Versi file backup tidak didukung oleh aplikasi ini.');
    }

    final rawCategories = decoded['categories'];
    final rawTransactions = decoded['transactions'];
    final rawBudgets = decoded['budgets'] ?? const <dynamic>[];
    final rawSettings = decoded['settings'] ?? const <dynamic>[];

    if (rawCategories is! List ||
        rawTransactions is! List ||
        rawBudgets is! List ||
        rawSettings is! List) {
      throw const FormatException('Struktur data di dalam backup rusak.');
    }

    // Validasi setiap kategori dan transaksi sebelum menyentuh database.
    final categoryIds = <int>{};
    var hasIncomeFallback = false;
    var hasExpenseFallback = false;
    for (final item in rawCategories) {
      if (item is! Map) {
        throw const FormatException('Data kategori tidak valid.');
      }
      final id = (item['id'] as num?)?.toInt();
      final name = (item['name'] as String?)?.trim() ?? '';
      final type = item['type'] as String?;
      if (id == null ||
          name.isEmpty ||
          (type != 'income' && type != 'expense')) {
        throw const FormatException('Terdapat kategori yang tidak lengkap.');
      }
      categoryIds.add(id);
      if (((item['is_fallback'] as num?) ?? 0) == 1) {
        if (type == 'income') hasIncomeFallback = true;
        if (type == 'expense') hasExpenseFallback = true;
      }
    }
    if (rawCategories.isEmpty || !hasIncomeFallback || !hasExpenseFallback) {
      throw const FormatException(
          'Daftar kategori pada file backup tidak lengkap.');
    }

    for (final item in rawTransactions) {
      if (item is! Map) {
        throw const FormatException('Data transaksi tidak valid.');
      }
      final type = item['type'] as String?;
      final amount = (item['amount'] as num?)?.toInt() ?? 0;
      final catId = (item['category_id'] as num?)?.toInt();
      final occurredAt = (item['occurred_at'] as num?)?.toInt();
      if ((type != 'income' && type != 'expense') ||
          amount <= 0 ||
          catId == null ||
          !categoryIds.contains(catId) ||
          occurredAt == null) {
        throw const FormatException(
            'Terdapat transaksi dengan nilai atau kategori tidak valid.');
      }
    }

    final db = await _app.db;
    return db.transaction((txn) async {
      // Pertahankan pengaturan keamanan (PIN/biometrik) lokal saat restore.
      final securityRows = await txn.query(
        'settings',
        where: 'key IN (?, ?, ?)',
        whereArgs: [
          SettingKeys.pinHash,
          SettingKeys.pinSalt,
          SettingKeys.biometricEnabled,
        ],
      );

      await txn.delete('budgets');
      await txn.delete('transactions');
      await txn.delete('categories');
      await txn.delete('settings');

      for (final raw in rawCategories) {
        final m = Map<String, Object?>.from(raw as Map);
        await txn.insert('categories', {
          'id': (m['id'] as num).toInt(),
          'name': (m['name'] as String).trim(),
          'type': m['type'] as String,
          'icon': (m['icon'] as String?) ?? 'other',
          'is_fallback': ((m['is_fallback'] as num?) ?? 0).toInt(),
          'sort_order': ((m['sort_order'] as num?) ?? 0).toInt(),
        });
      }

      for (final raw in rawTransactions) {
        final m = Map<String, Object?>.from(raw as Map);
        final now = DateTime.now().millisecondsSinceEpoch;
        await txn.insert('transactions', {
          if (m['id'] != null) 'id': (m['id'] as num).toInt(),
          'type': m['type'] as String,
          'amount': (m['amount'] as num).toInt(),
          'category_id': (m['category_id'] as num).toInt(),
          'occurred_at': (m['occurred_at'] as num).toInt(),
          'method': (m['method'] as String?) ?? '',
          'note': (m['note'] as String?) ?? '',
          'created_at': ((m['created_at'] as num?) ?? now).toInt(),
          'updated_at': ((m['updated_at'] as num?) ?? now).toInt(),
        });
      }

      var budgetCount = 0;
      for (final raw in rawBudgets) {
        if (raw is! Map) continue;
        final catId = (raw['category_id'] as num?)?.toInt();
        final amount = (raw['amount'] as num?)?.toInt() ?? 0;
        if (catId == null || !categoryIds.contains(catId) || amount <= 0) {
          continue;
        }
        await txn.insert(
          'budgets',
          {'category_id': catId, 'amount': amount},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        budgetCount++;
      }

      for (final raw in rawSettings) {
        if (raw is! Map) continue;
        final key = raw['key'] as String?;
        final value = raw['value']?.toString();
        if (key == null || value == null) continue;
        if (key == SettingKeys.pinHash ||
            key == SettingKeys.pinSalt ||
            key == SettingKeys.biometricEnabled) {
          continue;
        }
        await txn.insert(
          'settings',
          {'key': key, 'value': value},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      for (final r in securityRows) {
        await txn.insert(
          'settings',
          {'key': r['key'], 'value': r['value']},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      return BackupResult(
        categories: rawCategories.length,
        transactions: rawTransactions.length,
        budgets: budgetCount,
      );
    });
  }

  /// Menghapus seluruh transaksi, anggaran, dan mereset kategori + pengaturan.
  Future<void> resetAllData() async {
    final db = await _app.db;
    await db.transaction((txn) async {
      await txn.delete('budgets');
      await txn.delete('transactions');
      await txn.delete('categories');
      await txn.delete('settings');
      await AppDatabase.seedDefaults(txn);
    });
  }
}
