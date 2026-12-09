import 'package:flutter/material.dart';

import '../core/utils/period.dart';
import '../core/utils/wib_time.dart';
import '../data/db/app_database.dart';
import '../data/models/app_settings.dart';
import '../data/models/category.dart';
import '../data/models/recurring_expense.dart';
import '../data/models/savings.dart';
import '../data/models/transaction.dart';
import '../data/repositories/repositories.dart';
import '../services/backup_service.dart';
import '../services/finance_calculator.dart';
import '../services/security_service.dart';

class AppState extends ChangeNotifier {
  final AppDatabase database;
  final TransactionRepository txRepo;
  final CategoryRepository catRepo;
  final BudgetRepository budgetRepo;
  final SavingsRepository savingsRepo;
  final RecurringExpenseRepository recurringRepo;
  final SettingsRepository settingsRepo;
  final BackupService backupService;
  final SecurityService securityService;

  AppState({required this.database, SecurityService? securityService})
      : txRepo = TransactionRepository(database),
        catRepo = CategoryRepository(database),
        budgetRepo = BudgetRepository(database),
        savingsRepo = SavingsRepository(database),
        recurringRepo = RecurringExpenseRepository(database),
        settingsRepo = SettingsRepository(database),
        backupService = BackupService(database),
        securityService = securityService ?? SecurityService();

  bool _initialized = false;
  bool get initialized => _initialized;

  bool _locked = false;
  bool get locked => _locked;

  int _dataVersion = 0;
  int get dataVersion => _dataVersion;

  AppSettings _settings = const AppSettings();
  AppSettings get settings => _settings;

  List<CategoryModel> _categories = const [];
  List<CategoryModel> get categories => _categories;
  List<CategoryModel> categoriesOf(TxType type) =>
      _categories.where((c) => c.type == type).toList();

  List<BudgetModel> _budgets = const [];
  List<BudgetModel> get budgets => _budgets;

  List<SavingsAccountModel> _savingsAccounts = const [];
  List<SavingsAccountModel> get savingsAccounts => _savingsAccounts;

  /// Total saldo seluruh rekening tabungan (terpisah dari saldo utama).
  int get totalSavingsBalance =>
      _savingsAccounts.fold<int>(0, (sum, a) => sum + a.balance);

  List<RecurringExpenseModel> _recurringExpenses = const [];
  List<RecurringExpenseModel> get recurringExpenses => _recurringExpenses;

  int get totalMonthlyRecurring => _recurringExpenses
      .where((r) => r.isActive)
      .fold<int>(0, (sum, r) => sum + r.amount);

  int get paidMonthlyRecurring => _recurringExpenses
      .where((r) => r.isActive && r.isPaidThisMonth)
      .fold<int>(0, (sum, r) => sum + r.amount);

  int get unpaidMonthlyRecurring =>
      totalMonthlyRecurring - paidMonthlyRecurring;

  int get unpaidRecurringCount =>
      _recurringExpenses.where((r) => r.isActive && !r.isPaidThisMonth).length;

  // Ringkasan saldo & periode tetap (hari ini, bulan ini)
  int _lifetimeIncome = 0;
  int _lifetimeExpense = 0;
  int get currentBalance => FinanceCalculator.balance(
      _settings.initialBalance, _lifetimeIncome, _lifetimeExpense);

  Summary _todaySummary = Summary.zero;
  Summary get todaySummary => _todaySummary;

  Summary _monthSummary = Summary.zero;
  Summary get monthSummary => _monthSummary;

  Map<int, int> _monthExpenseByCategory = const {};
  Map<int, int> get monthExpenseByCategory => _monthExpenseByCategory;

  // Periode dashboard aktif
  Period _dashboardPeriod = Period.of(PeriodType.thisMonth);
  Period get dashboardPeriod => _dashboardPeriod;

  List<TransactionModel> _periodTransactions = const [];
  List<TransactionModel> get periodTransactions => _periodTransactions;

  Summary _periodSummary = Summary.zero;
  Summary get periodSummary => _periodSummary;

  List<TransactionModel> _recentTransactions = const [];
  List<TransactionModel> get recentTransactions => _recentTransactions;

  int _totalTxCount = 0;
  int get totalTxCount => _totalTxCount;

  /// Rata-rata pendapatan bersih harian pada periode terpilih di dashboard.
  double get averageNetPerDay => FinanceCalculator.averageNetPerDay(
        _periodSummary,
        _dashboardPeriod.range.dayCount,
      );

  /// Inisialisasi seluruh state dari SQLite.
  Future<void> init() async {
    await reloadAll();
    if (_settings.pinEnabled) {
      _locked = true;
    }
    _initialized = true;
    notifyListeners();
  }

  Future<void> reloadAll() async {
    final rawSettings = await settingsRepo.all();
    _settings = AppSettings.fromMap(rawSettings);
    _categories = await catRepo.all();
    _budgets = await budgetRepo.all();
    _savingsAccounts = await savingsRepo.allAccounts();
    _recurringExpenses = await recurringRepo.all();
    await _refreshAggregates();
    _dataVersion++;
    notifyListeners();
  }

  Future<void> _refreshAggregates() async {
    final totals = await txRepo.lifetimeTotals();
    _lifetimeIncome = totals.income;
    _lifetimeExpense = totals.expense;
    _totalTxCount = await txRepo.count();

    final now = WibTime.now();
    final todayRange = Period.of(PeriodType.today, now: now).range;
    final monthRange = Period.of(PeriodType.thisMonth, now: now).range;

    // Jika periode bukan custom, perbarui rentang agar selalu mengikuti hari ini.
    if (_dashboardPeriod.type != PeriodType.custom) {
      _dashboardPeriod = Period.of(_dashboardPeriod.type, now: now);
    }

    final todayTxs = await txRepo.query(TxQuery(
      startEpoch: todayRange.startEpoch,
      endEpoch: todayRange.endEpochExclusive,
    ));
    _todaySummary = FinanceCalculator.summarize(todayTxs);

    final monthTxs = await txRepo.query(TxQuery(
      startEpoch: monthRange.startEpoch,
      endEpoch: monthRange.endEpochExclusive,
    ));
    _monthSummary = FinanceCalculator.summarize(monthTxs);
    _monthExpenseByCategory = FinanceCalculator.expenseByCategory(monthTxs);

    _periodTransactions = await txRepo.query(TxQuery(
      startEpoch: _dashboardPeriod.range.startEpoch,
      endEpoch: _dashboardPeriod.range.endEpochExclusive,
    ));
    _periodSummary = FinanceCalculator.summarize(_periodTransactions);

    _recentTransactions = await txRepo.recent(8);
  }

  Future<void> setDashboardPeriod(PeriodType type, {DateRange? custom}) async {
    _dashboardPeriod = Period.of(type, custom: custom);
    _periodTransactions = await txRepo.query(TxQuery(
      startEpoch: _dashboardPeriod.range.startEpoch,
      endEpoch: _dashboardPeriod.range.endEpochExclusive,
    ));
    _periodSummary = FinanceCalculator.summarize(_periodTransactions);
    notifyListeners();
  }

  // ---- Transaksi ----

  Future<int> addTransaction({
    required TxType type,
    required int amount,
    required int categoryId,
    required int occurredAt,
    required String method,
    String note = '',
  }) async {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final tx = TransactionModel(
      type: type,
      amount: amount,
      categoryId: categoryId,
      occurredAt: occurredAt,
      method: method,
      note: note.trim(),
      createdAt: nowMs,
      updatedAt: nowMs,
    );
    final id = await txRepo.insert(tx);
    await _refreshAggregates();
    _dataVersion++;
    notifyListeners();
    return id;
  }

  Future<void> updateTransaction(TransactionModel tx) async {
    final updated = tx.copyWith(
      note: tx.note.trim(),
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    await txRepo.update(updated);
    await _refreshAggregates();
    _dataVersion++;
    notifyListeners();
  }

  Future<void> deleteTransaction(int id) async {
    await txRepo.delete(id);
    await _refreshAggregates();
    _dataVersion++;
    notifyListeners();
  }

  // ---- Kategori ----

  Future<void> addCategory({
    required String name,
    required TxType type,
    required String icon,
  }) async {
    await catRepo.insert(CategoryModel(name: name, type: type, icon: icon));
    _categories = await catRepo.all();
    _dataVersion++;
    notifyListeners();
  }

  Future<void> updateCategory(CategoryModel cat) async {
    await catRepo.update(cat);
    _categories = await catRepo.all();
    await _refreshAggregates();
    _dataVersion++;
    notifyListeners();
  }

  Future<int> deleteCategory(CategoryModel cat) async {
    final moved = await catRepo.delete(cat);
    _categories = await catRepo.all();
    _budgets = await budgetRepo.all();
    _savingsAccounts = await savingsRepo.allAccounts();
    _recurringExpenses = await recurringRepo.all();
    await _refreshAggregates();
    _dataVersion++;
    notifyListeners();
    return moved;
  }

  // ---- Target & Anggaran ----

  Future<void> updateGoals({
    required bool enabled,
    required int dailyIncome,
    required int monthlyIncome,
    required int monthlyExpenseLimit,
    required int savingsTarget,
  }) async {
    await settingsRepo.setMany({
      SettingKeys.goalsEnabled: enabled ? '1' : '0',
      SettingKeys.dailyIncomeTarget: dailyIncome.toString(),
      SettingKeys.monthlyIncomeTarget: monthlyIncome.toString(),
      SettingKeys.monthlyExpenseLimit: monthlyExpenseLimit.toString(),
      SettingKeys.savingsTarget: savingsTarget.toString(),
    });
    await reloadAll();
  }

  Future<void> setBudgetsEnabled(bool enabled) async {
    await settingsRepo.set(SettingKeys.budgetsEnabled, enabled ? '1' : '0');
    await reloadAll();
  }

  Future<void> saveBudget(int categoryId, int amount) async {
    await budgetRepo.upsert(categoryId, amount);
    _budgets = await budgetRepo.all();
    _dataVersion++;
    notifyListeners();
  }

  Future<void> deleteBudget(int categoryId) async {
    await budgetRepo.delete(categoryId);
    _budgets = await budgetRepo.all();
    _dataVersion++;
    notifyListeners();
  }

  // ---- Rekening Tabungan (terpisah dari saldo utama) ----

  Future<int> addSavingsAccount({
    required String name,
    String bankOrPlace = '',
    int targetAmount = 0,
    String icon = 'savings',
    int initialDeposit = 0,
  }) async {
    final id = await savingsRepo.insertAccount(
      name: name,
      bankOrPlace: bankOrPlace,
      targetAmount: targetAmount,
      icon: icon,
      initialDeposit: initialDeposit,
      occurredAt: WibTime.toEpoch(WibTime.now()),
    );
    _savingsAccounts = await savingsRepo.allAccounts();
    _dataVersion++;
    notifyListeners();
    return id;
  }

  Future<void> updateSavingsAccount(SavingsAccountModel acc) async {
    await savingsRepo.updateAccount(acc);
    _savingsAccounts = await savingsRepo.allAccounts();
    _dataVersion++;
    notifyListeners();
  }

  Future<void> deleteSavingsAccount(int accountId) async {
    await savingsRepo.deleteAccount(accountId);
    _savingsAccounts = await savingsRepo.allAccounts();
    _dataVersion++;
    notifyListeners();
  }

  Future<int> addSavingsEntry({
    required int accountId,
    required SavingsEntryKind kind,
    required int amount,
    required int occurredAt,
    String note = '',
  }) async {
    final id = await savingsRepo.addEntry(
      accountId: accountId,
      kind: kind,
      amount: amount,
      occurredAt: occurredAt,
      note: note,
    );
    _savingsAccounts = await savingsRepo.allAccounts();
    _dataVersion++;
    notifyListeners();
    return id;
  }

  Future<void> deleteSavingsEntry(int entryId) async {
    await savingsRepo.deleteEntry(entryId);
    _savingsAccounts = await savingsRepo.allAccounts();
    _dataVersion++;
    notifyListeners();
  }

  // ---- Pengeluaran Rutin Bulanan ----

  Future<int> addRecurringExpense({
    required String name,
    required int amount,
    required int categoryId,
    required int dueDay,
    required String method,
    String note = '',
  }) async {
    final id = await recurringRepo.insert(
      name: name,
      amount: amount,
      categoryId: categoryId,
      dueDay: dueDay,
      method: method,
      note: note,
    );
    _recurringExpenses = await recurringRepo.all();
    _dataVersion++;
    notifyListeners();
    return id;
  }

  Future<void> updateRecurringExpense(RecurringExpenseModel item) async {
    await recurringRepo.update(item);
    _recurringExpenses = await recurringRepo.all();
    _dataVersion++;
    notifyListeners();
  }

  Future<void> toggleRecurringActive(RecurringExpenseModel item, bool active) async {
    await recurringRepo.update(item.copyWith(isActive: active));
    _recurringExpenses = await recurringRepo.all();
    _dataVersion++;
    notifyListeners();
  }

  Future<void> deleteRecurringExpense(int id) async {
    await recurringRepo.delete(id);
    _recurringExpenses = await recurringRepo.all();
    _dataVersion++;
    notifyListeners();
  }

  /// Mencatat pembayaran pengeluaran rutin bulan ini sebagai transaksi pengeluaran
  /// nyata dan menandainya lunas untuk bulan berjalan.
  Future<void> payRecurringExpense(RecurringExpenseModel item) async {
    final monthKey = RecurringExpenseModel.currentMonthKey();
    if (item.isPaidForMonth(monthKey)) return;
    final nowEpoch = WibTime.toEpoch(WibTime.now());
    final noteText = item.note.isEmpty
        ? 'Rutin bulanan: ${item.name}'
        : 'Rutin bulanan: ${item.name} (${item.note})';
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    await txRepo.insert(TransactionModel(
      type: TxType.expense,
      amount: item.amount,
      categoryId: item.categoryId,
      occurredAt: nowEpoch,
      method: item.method,
      note: noteText,
      createdAt: nowMs,
      updatedAt: nowMs,
    ));
    await recurringRepo.markPaidMonth(item.id!, monthKey);
    _recurringExpenses = await recurringRepo.all();
    await _refreshAggregates();
    _dataVersion++;
    notifyListeners();
  }

  /// Membayar sekaligus seluruh pengeluaran rutin aktif yang belum dibayar bulan ini.
  Future<int> payAllUnpaidRecurring() async {
    final pending = _recurringExpenses
        .where((r) => r.isActive && !r.isPaidThisMonth)
        .toList();
    if (pending.isEmpty) return 0;
    final monthKey = RecurringExpenseModel.currentMonthKey();
    final nowEpoch = WibTime.toEpoch(WibTime.now());
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    for (final item in pending) {
      final noteText = item.note.isEmpty
          ? 'Rutin bulanan: ${item.name}'
          : 'Rutin bulanan: ${item.name} (${item.note})';
      await txRepo.insert(TransactionModel(
        type: TxType.expense,
        amount: item.amount,
        categoryId: item.categoryId,
        occurredAt: nowEpoch,
        method: item.method,
        note: noteText,
        createdAt: nowMs,
        updatedAt: nowMs,
      ));
      await recurringRepo.markPaidMonth(item.id!, monthKey);
    }
    _recurringExpenses = await recurringRepo.all();
    await _refreshAggregates();
    _dataVersion++;
    notifyListeners();
    return pending.length;
  }

  // ---- Pengaturan Umum & Keamanan ----

  Future<void> setInitialBalance(int amount) async {
    await settingsRepo.set(SettingKeys.initialBalance, amount.toString());
    await reloadAll();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    await settingsRepo.set(
        SettingKeys.themeMode, AppSettings.themeModeValue(mode));
    await reloadAll();
  }

  Future<void> setPin(String pin) async {
    final salt = SecurityService.generateSalt();
    final hash = SecurityService.hashPin(pin, salt);
    await settingsRepo.setMany({
      SettingKeys.pinSalt: salt,
      SettingKeys.pinHash: hash,
    });
    await reloadAll();
  }

  Future<void> disablePin() async {
    await settingsRepo.setMany({
      SettingKeys.pinHash: null,
      SettingKeys.pinSalt: null,
      SettingKeys.biometricEnabled: '0',
    });
    _locked = false;
    await reloadAll();
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    await settingsRepo.set(SettingKeys.biometricEnabled, enabled ? '1' : '0');
    await reloadAll();
  }

  bool verifyPin(String pin) =>
      SecurityService.verifyPin(pin, _settings.pinHash, _settings.pinSalt);

  void unlock() {
    if (_locked) {
      _locked = false;
      notifyListeners();
    }
  }

  void lockIfEnabled() {
    if (_settings.pinEnabled && !_locked) {
      _locked = true;
      notifyListeners();
    }
  }

  // ---- Backup & Reset ----

  Future<BackupResult> restoreFromJson(String jsonStr) async {
    final result = await backupService.restoreJson(jsonStr);
    await reloadAll();
    return result;
  }

  Future<void> resetAllData() async {
    await backupService.resetAllData();
    _locked = false;
    await reloadAll();
  }
}
