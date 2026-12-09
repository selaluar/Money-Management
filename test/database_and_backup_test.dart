import 'package:flutter_test/flutter_test.dart';
import 'package:moneydaily/core/utils/wib_time.dart';
import 'package:moneydaily/data/db/app_database.dart';
import 'package:moneydaily/data/models/savings.dart';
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

  test('rekening tabungan terpisah total dari saldo utama & mendukung backup/restore',
      () async {
    await app.setInitialBalance(500000);
    final incCat = app.categoriesOf(TxType.income).first.id!;
    await app.addTransaction(
      type: TxType.income,
      amount: 100000,
      categoryId: incCat,
      occurredAt: WibTime.toEpoch(WibTime.now()),
      method: 'Tunai',
    );
    expect(app.currentBalance, 600000);

    // Buat rekening tabungan dengan saldo awal 250.000
    final accId = await app.addSavingsAccount(
      name: 'Dana Darurat',
      bankOrPlace: 'SeaBank',
      targetAmount: 1000000,
      initialDeposit: 250000,
    );
    await app.addSavingsEntry(
      accountId: accId,
      kind: SavingsEntryKind.deposit,
      amount: 150000,
      occurredAt: WibTime.toEpoch(WibTime.now()),
      note: 'Sisihkan mingguan',
    );
    await app.addSavingsEntry(
      accountId: accId,
      kind: SavingsEntryKind.withdraw,
      amount: 50000,
      occurredAt: WibTime.toEpoch(WibTime.now()),
      note: 'Tarik darurat',
    );

    // Saldo tabungan = 250rb + 150rb - 50rb = 350rb
    expect(app.totalSavingsBalance, 350000);
    // Saldo utama & pemasukan/pengeluaran TIDAK berubah sedikit pun!
    expect(app.currentBalance, 600000);
    expect(app.todaySummary.income, 100000);
    expect(app.todaySummary.expense, 0);

    // Tarik melebihi saldo tabungan ditolak
    expect(
      () => app.addSavingsEntry(
        accountId: accId,
        kind: SavingsEntryKind.withdraw,
        amount: 400000,
        occurredAt: WibTime.toEpoch(WibTime.now()),
      ),
      throwsStateError,
    );

    // Backup -> Reset -> Restore menjaga data rekening tabungan
    final json = await app.backupService.exportJson();
    await app.resetAllData();
    expect(app.savingsAccounts, isEmpty);
    expect(app.totalSavingsBalance, 0);

    await app.restoreFromJson(json);
    expect(app.savingsAccounts.length, 1);
    expect(app.savingsAccounts.first.name, 'Dana Darurat');
    expect(app.totalSavingsBalance, 350000);
    expect(app.currentBalance, 600000);
  });

  test('pengeluaran rutin bulanan: tambah, bayar (catat transaksi), & backup/restore',
      () async {
    await app.setInitialBalance(2000000);
    final expCat = app.categoriesOf(TxType.expense).first.id!;

    await app.addRecurringExpense(
      name: 'Bayar Kos',
      amount: 800000,
      categoryId: expCat,
      dueDay: 5,
      method: 'Transfer Bank',
    );
    await app.addRecurringExpense(
      name: 'WiFi',
      amount: 250000,
      categoryId: expCat,
      dueDay: 15,
      method: 'E-Wallet',
    );

    expect(app.totalMonthlyRecurring, 1050000);
    expect(app.unpaidMonthlyRecurring, 1050000);
    expect(app.unpaidRecurringCount, 2);

    // Bayar satu tagihan -> saldo berkurang 800rb & tercatat di transaksi
    await app.payRecurringExpense(app.recurringExpenses.first);
    expect(app.paidMonthlyRecurring, 800000);
    expect(app.unpaidMonthlyRecurring, 250000);
    expect(app.unpaidRecurringCount, 1);
    expect(app.currentBalance, 1200000);
    expect(app.monthSummary.expense, 800000);

    // Bayar sisa tagihan sekaligus
    final paidCount = await app.payAllUnpaidRecurring();
    expect(paidCount, 1);
    expect(app.unpaidRecurringCount, 0);
    expect(app.currentBalance, 950000);
    expect(app.totalTxCount, 2);

    // Backup & Restore menjaga daftar pengeluaran rutin beserta status lunasnya
    final json = await app.backupService.exportJson();
    await app.resetAllData();
    expect(app.recurringExpenses, isEmpty);

    await app.restoreFromJson(json);
    expect(app.recurringExpenses.length, 2);
    expect(app.unpaidRecurringCount, 0);
    expect(app.currentBalance, 950000);
  });
}
