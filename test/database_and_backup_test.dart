import 'package:flutter_test/flutter_test.dart';
import 'package:moneydaily/core/utils/wib_time.dart';
import 'package:moneydaily/data/db/app_database.dart';
import 'package:moneydaily/data/models/transaction.dart';
import 'package:moneydaily/services/export_service.dart';
import 'package:moneydaily/state/app_state.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late AppDatabase db;
  late AppState app;

  setUp(() async {
    db = AppDatabase(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    app = AppState(database: db);
    await app.init();
  });

  tearDown(() async {
    await db.close();
  });

  test('seed kategori bawaan (8 pemasukan, 12 pengeluaran)', () {
    expect(app.categoriesOf(TxType.income).length, 8);
    expect(app.categoriesOf(TxType.expense).length, 12);
  });

  test('CRUD transaksi, saldo awal, dan update otomatis statistik', () async {
    await app.setInitialBalance(1000000);
    expect(app.currentBalance, 1000000);
    expect(app.todaySummary.income, 0);
    expect(app.monthSummary.income, 0);

    final nowEpoch = WibTime.toEpoch(WibTime.now());
    final incCat = app.categoriesOf(TxType.income).first.id!;
    final expCat = app.categoriesOf(TxType.expense).first.id!;

    final txId = await app.addTransaction(
      type: TxType.income,
      amount: 150000,
      categoryId: incCat,
      occurredAt: nowEpoch,
      method: 'Tunai',
      note: 'Orderan pagi',
    );
    await app.addTransaction(
      type: TxType.expense,
      amount: 25000,
      categoryId: expCat,
      occurredAt: nowEpoch,
      method: 'QRIS',
      note: 'Bensin',
    );

    expect(app.todaySummary.income, 150000);
    expect(app.todaySummary.expense, 25000);
    expect(app.todaySummary.net, 125000);
    expect(app.currentBalance, 1125000);

    // Edit transaksi pemasukan -> 200.000
    final existing = (await app.txRepo.byId(txId))!;
    await app.updateTransaction(existing.copyWith(amount: 200000));
    expect(app.todaySummary.income, 200000);
    expect(app.currentBalance, 1175000);

    // Hapus transaksi pemasukan
    await app.deleteTransaction(txId);
    expect(app.todaySummary.income, 0);
    expect(app.todaySummary.net, -25000);
    expect(app.currentBalance, 975000);
  });

  test('menolak nominal <= 0', () async {
    final incCat = app.categoriesOf(TxType.income).first.id!;
    expect(
      () => app.addTransaction(
        type: TxType.income,
        amount: 0,
        categoryId: incCat,
        occurredAt: WibTime.toEpoch(WibTime.now()),
        method: 'Tunai',
      ),
      throwsArgumentError,
    );
  });

  test('hapus kategori memindahkan transaksi ke kategori lainnya', () async {
    await app.addCategory(name: 'Kopi', type: TxType.expense, icon: 'coffee');
    final kopi = app
        .categoriesOf(TxType.expense)
        .firstWhere((c) => c.name == 'Kopi');
    final id = await app.addTransaction(
      type: TxType.expense,
      amount: 18000,
      categoryId: kopi.id!,
      occurredAt: WibTime.toEpoch(WibTime.now()),
      method: 'Tunai',
    );

    final moved = await app.deleteCategory(kopi);
    expect(moved, 1);
    final updated = (await app.txRepo.byId(id))!;
    expect(updated.categoryName, 'Pengeluaran lainnya');
  });

  test('backup JSON, reset, dan restore data berjalan akurat', () async {
    await app.setInitialBalance(300000);
    final incCat = app.categoriesOf(TxType.income).first.id!;
    await app.addTransaction(
      type: TxType.income,
      amount: 170000,
      categoryId: incCat,
      occurredAt: WibTime.toEpoch(WibTime.now()),
      method: 'Transfer Bank',
      note: 'Gaji harian',
    );

    final backupJson = await app.backupService.exportJson();

    // Reset semua data
    await app.resetAllData();
    expect(app.totalTxCount, 0);
    expect(app.currentBalance, 0);

    // Pulihkan dari backup
    final res = await app.restoreFromJson(backupJson);
    expect(res.transactions, 1);
    expect(app.totalTxCount, 1);
    expect(app.settings.initialBalance, 300000);
    expect(app.currentBalance, 470000);

    // File korup ditolak
    expect(
      () => app.restoreFromJson('{"app":"Other"}'),
      throwsFormatException,
    );
  });

  test('CSV export menghasilkan format valid', () async {
    final incCat = app.categoriesOf(TxType.income).first.id!;
    await app.addTransaction(
      type: TxType.income,
      amount: 75000,
      categoryId: incCat,
      occurredAt: WibTime.toEpoch(WibTime.wall(2026, 12, 8, 9, 30)),
      method: 'Tunai',
      note: 'Jualan, pagi',
    );
    final txs = await app.txRepo.recent(10);
    final csv = ExportService.buildCsv(txs);
    expect(csv, contains('Tanggal (WIB)'));
    expect(csv, contains('2026-12-08,09:30,Pemasukan'));
    expect(csv, contains('"Jualan, pagi"'));
  });
}
