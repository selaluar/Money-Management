import 'package:flutter/material.dart';

/// Kunci pengaturan yang disimpan di tabel `settings`.
class SettingKeys {
  SettingKeys._();
  static const initialBalance = 'initial_balance';
  static const themeMode = 'theme_mode';
  static const pinHash = 'pin_hash';
  static const pinSalt = 'pin_salt';
  static const biometricEnabled = 'biometric_enabled';
  static const goalsEnabled = 'goals_enabled';
  static const dailyIncomeTarget = 'goal_daily_income';
  static const monthlyIncomeTarget = 'goal_monthly_income';
  static const monthlyExpenseLimit = 'goal_monthly_expense_limit';
  static const savingsTarget = 'goal_savings';
  static const budgetsEnabled = 'budgets_enabled';
  static const onboarded = 'onboarded';
}

class AppSettings {
  final int initialBalance;
  final ThemeMode themeMode;
  final String? pinHash;
  final String? pinSalt;
  final bool biometricEnabled;
  final bool goalsEnabled;

  /// Nilai 0 berarti target tersebut tidak aktif.
  final int dailyIncomeTarget;
  final int monthlyIncomeTarget;
  final int monthlyExpenseLimit;
  final int savingsTarget;
  final bool budgetsEnabled;

  const AppSettings({
    this.initialBalance = 0,
    this.themeMode = ThemeMode.system,
    this.pinHash,
    this.pinSalt,
    this.biometricEnabled = false,
    this.goalsEnabled = false,
    this.dailyIncomeTarget = 0,
    this.monthlyIncomeTarget = 0,
    this.monthlyExpenseLimit = 0,
    this.savingsTarget = 0,
    this.budgetsEnabled = false,
  });

  bool get pinEnabled => pinHash != null && pinHash!.isNotEmpty;

  factory AppSettings.fromMap(Map<String, String> m) {
    int i(String k) => int.tryParse(m[k] ?? '') ?? 0;
    bool b(String k) => m[k] == '1';
    return AppSettings(
      initialBalance: i(SettingKeys.initialBalance),
      themeMode: switch (m[SettingKeys.themeMode]) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      },
      pinHash: m[SettingKeys.pinHash],
      pinSalt: m[SettingKeys.pinSalt],
      biometricEnabled: b(SettingKeys.biometricEnabled),
      goalsEnabled: b(SettingKeys.goalsEnabled),
      dailyIncomeTarget: i(SettingKeys.dailyIncomeTarget),
      monthlyIncomeTarget: i(SettingKeys.monthlyIncomeTarget),
      monthlyExpenseLimit: i(SettingKeys.monthlyExpenseLimit),
      savingsTarget: i(SettingKeys.savingsTarget),
      budgetsEnabled: b(SettingKeys.budgetsEnabled),
    );
  }

  static String themeModeValue(ThemeMode m) => switch (m) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
      };
}
