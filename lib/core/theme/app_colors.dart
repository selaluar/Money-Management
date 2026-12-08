import 'package:flutter/material.dart';

/// Palet warna MoneyDaily. Navy sebagai warna utama, hijau untuk pemasukan,
/// merah untuk pengeluaran, sisanya netral (slate).
class AppColors {
  AppColors._();

  // Brand
  static const navy = Color(0xFF14284B);
  static const navyDeep = Color(0xFF0D1B35);
  static const navySoft = Color(0xFF2A4A7F);
  static const navyOnDark = Color(0xFF8FB0EA);

  // Semantik
  static const income = Color(0xFF128A4F);
  static const incomeOnDark = Color(0xFF3FCB84);
  static const expense = Color(0xFFD23F3F);
  static const expenseOnDark = Color(0xFFFF6B6B);

  // Netral terang
  static const bgLight = Color(0xFFF5F6F8);
  static const surfaceLight = Color(0xFFFFFFFF);
  static const lineLight = Color(0xFFE6E8EC);
  static const textLight = Color(0xFF111827);
  static const mutedLight = Color(0xFF6B7280);

  // Netral gelap
  static const bgDark = Color(0xFF0B1220);
  static const surfaceDark = Color(0xFF131C2E);
  static const lineDark = Color(0xFF243049);
  static const textDark = Color(0xFFE8ECF3);
  static const mutedDark = Color(0xFF8B95A7);

  static const neutralIndicator = Color(0xFF9CA3AF);
}

/// Warna yang menyesuaikan mode terang/gelap.
@immutable
class FinanceColors extends ThemeExtension<FinanceColors> {
  final Color income;
  final Color expense;
  final Color incomeContainer;
  final Color expenseContainer;
  final Color muted;
  final Color line;
  final Color hero;
  final Color onHero;
  final Color neutral;

  const FinanceColors({
    required this.income,
    required this.expense,
    required this.incomeContainer,
    required this.expenseContainer,
    required this.muted,
    required this.line,
    required this.hero,
    required this.onHero,
    required this.neutral,
  });

  static const light = FinanceColors(
    income: AppColors.income,
    expense: AppColors.expense,
    incomeContainer: Color(0xFFE6F4EC),
    expenseContainer: Color(0xFFFBEAEA),
    muted: AppColors.mutedLight,
    line: AppColors.lineLight,
    hero: AppColors.navy,
    onHero: Colors.white,
    neutral: AppColors.neutralIndicator,
  );

  static const dark = FinanceColors(
    income: AppColors.incomeOnDark,
    expense: AppColors.expenseOnDark,
    incomeContainer: Color(0xFF12301F),
    expenseContainer: Color(0xFF3A1A1C),
    muted: AppColors.mutedDark,
    line: AppColors.lineDark,
    hero: Color(0xFF1A2D52),
    onHero: Colors.white,
    neutral: Color(0xFF6B7280),
  );

  Color forSign(int value) => value > 0
      ? income
      : value < 0
          ? expense
          : muted;

  @override
  FinanceColors copyWith({
    Color? income,
    Color? expense,
    Color? incomeContainer,
    Color? expenseContainer,
    Color? muted,
    Color? line,
    Color? hero,
    Color? onHero,
    Color? neutral,
  }) =>
      FinanceColors(
        income: income ?? this.income,
        expense: expense ?? this.expense,
        incomeContainer: incomeContainer ?? this.incomeContainer,
        expenseContainer: expenseContainer ?? this.expenseContainer,
        muted: muted ?? this.muted,
        line: line ?? this.line,
        hero: hero ?? this.hero,
        onHero: onHero ?? this.onHero,
        neutral: neutral ?? this.neutral,
      );

  @override
  FinanceColors lerp(ThemeExtension<FinanceColors>? other, double t) {
    if (other is! FinanceColors) return this;
    return FinanceColors(
      income: Color.lerp(income, other.income, t)!,
      expense: Color.lerp(expense, other.expense, t)!,
      incomeContainer: Color.lerp(incomeContainer, other.incomeContainer, t)!,
      expenseContainer:
          Color.lerp(expenseContainer, other.expenseContainer, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      line: Color.lerp(line, other.line, t)!,
      hero: Color.lerp(hero, other.hero, t)!,
      onHero: Color.lerp(onHero, other.onHero, t)!,
      neutral: Color.lerp(neutral, other.neutral, t)!,
    );
  }
}

extension FinanceColorsX on BuildContext {
  FinanceColors get fc => Theme.of(this).extension<FinanceColors>()!;
}
