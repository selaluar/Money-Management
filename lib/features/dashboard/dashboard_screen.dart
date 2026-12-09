import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/period.dart';
import '../../data/models/transaction.dart';
import '../../services/finance_calculator.dart';
import '../../state/app_state.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/period_selector.dart';
import '../../widgets/transaction_detail_sheet.dart';
import '../../widgets/transaction_tile.dart';
import '../calendar/calendar_screen.dart';
import '../goals/goals_screen.dart';
import '../recurring/recurring_expenses_screen.dart';
import '../savings/savings_screen.dart';
import '../transactions/transaction_form_screen.dart';

class DashboardScreen extends StatelessWidget {
  final VoidCallback onSeeAllHistory;

  const DashboardScreen({super.key, required this.onSeeAllHistory});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fc = context.fc;
    final cs = Theme.of(context).colorScheme;
    final period = app.dashboardPeriod;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/images/app_icon.png',
                width: 30,
                height: 30,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 10),
            const Flexible(
              child: Text(
                'MoneyDaily',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Kalender Keuangan',
            icon: const Icon(Icons.calendar_month_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const CalendarScreen()),
            ),
          ),
          IconButton(
            tooltip: 'Target & Anggaran',
            icon: const Icon(Icons.flag_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const GoalsScreen()),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: app.reloadAll,
        child: ListView(
          padding: const EdgeInsets.only(top: Gap.sm, bottom: 96),
          children: [
            // Hero Saldo Saat Ini
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.page),
              child: Container(
                padding: const EdgeInsets.all(Gap.xl),
                decoration: BoxDecoration(
                  color: fc.hero,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Saldo Saat Ini',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: fc.onHero.withValues(alpha: 0.78),
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'WIB',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        Rupiah.format(app.currentBalance),
                        style: const TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -0.6,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(height: Gap.lg),
                    Container(
                      padding: const EdgeInsets.all(Gap.md),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _HeroStat(
                              label: 'Bersih Hari Ini',
                              value: Rupiah.format(
                                app.todaySummary.net,
                                withSign: true,
                              ),
                              color: app.todaySummary.net >= 0
                                  ? const Color(0xFF6EE7B7)
                                  : const Color(0xFFFCA5A5),
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 28,
                            color: Colors.white.withValues(alpha: 0.16),
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(left: Gap.md),
                              child: _HeroStat(
                                label: 'Bersih Bulan Ini',
                                value: Rupiah.format(
                                  app.monthSummary.net,
                                  withSign: true,
                                ),
                                color: app.monthSummary.net >= 0
                                    ? const Color(0xFF6EE7B7)
                                    : const Color(0xFFFCA5A5),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: Gap.lg),

            // Kartu Ringkasan Rekening Tabungan & Pengeluaran Rutin Bulanan
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.page),
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    InkWell(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                            builder: (_) => const SavingsScreen()),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Gap.lg,
                          vertical: Gap.md + 2,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: cs.primaryContainer,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.md),
                              ),
                              child: Icon(
                                Icons.savings_outlined,
                                color: cs.onPrimaryContainer,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: Gap.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Rekening Tabungan',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    app.savingsAccounts.isEmpty
                                        ? 'Terpisah dari saldo utama · Buat rekening'
                                        : '${app.savingsAccounts.length} rekening · Terpisah dari saldo utama',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: fc.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: Gap.sm),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  Rupiah.format(app.totalSavingsBalance),
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    color: cs.primary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                                Text(
                                  'Kelola →',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: fc.muted,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    Divider(color: fc.line, indent: 68),
                    InkWell(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                            builder: (_) => const RecurringExpensesScreen()),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Gap.lg,
                          vertical: Gap.md + 2,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: fc.expenseContainer,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.md),
                              ),
                              child: Icon(
                                Icons.event_repeat_rounded,
                                color: fc.expense,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: Gap.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Pengeluaran Rutin Bulanan',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    app.recurringExpenses.isEmpty
                                        ? 'Atur tagihan tetap (kos, listrik, WiFi)'
                                        : app.unpaidRecurringCount == 0
                                            ? 'Semua tagihan bulan ini sudah lunas'
                                            : '${app.unpaidRecurringCount} tagihan belum dibayar bulan ini',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: app.unpaidRecurringCount > 0
                                          ? fc.expense
                                          : fc.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: Gap.sm),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  Rupiah.format(app.unpaidRecurringCount > 0
                                      ? app.unpaidMonthlyRecurring
                                      : app.totalMonthlyRecurring),
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    color: app.unpaidRecurringCount > 0
                                        ? fc.expense
                                        : cs.onSurface,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                                Text(
                                  app.unpaidRecurringCount > 0
                                      ? 'Sisa →'
                                      : 'Atur →',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: fc.muted,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: Gap.md),

            // Ringkasan Hari Ini & Bulan Ini (struktur tabel bersih tanpa kartu bertumpuk)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.page),
              child: Card(
                child: Column(
                  children: [
                    _SnapshotBlock(
                      title: 'Hari Ini',
                      summary: app.todaySummary,
                    ),
                    Divider(color: fc.line),
                    _SnapshotBlock(
                      title: 'Bulan Ini',
                      summary: app.monthSummary,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: Gap.xl),

            // Selector Periode Analisis
            SectionHeader(
              title: 'Ringkasan Periode',
              actionLabel: DateFmt.range(period.range.start, period.range.end),
              onAction: () {},
            ),
            const SizedBox(height: Gap.sm),
            PeriodSelector(
              selected: period,
              onChanged: app.setDashboardPeriod,
            ),
            const SizedBox(height: Gap.md),

            // Metrik Periode & Grafik Perkembangan
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.page),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(Gap.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _MiniMetric(
                              label: 'Pemasukan',
                              value: Rupiah.format(app.periodSummary.income),
                              color: fc.income,
                            ),
                          ),
                          const SizedBox(width: Gap.sm),
                          Expanded(
                            child: _MiniMetric(
                              label: 'Pengeluaran',
                              value: Rupiah.format(app.periodSummary.expense),
                              color: fc.expense,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: Gap.md),
                      Row(
                        children: [
                          Expanded(
                            child: _MiniMetric(
                              label: 'Pendapatan Bersih',
                              value: Rupiah.format(
                                app.periodSummary.net,
                                withSign: true,
                              ),
                              color: fc.forSign(app.periodSummary.net),
                            ),
                          ),
                          const SizedBox(width: Gap.sm),
                          Expanded(
                            child: _MiniMetric(
                              label: 'Rata-rata Bersih/Hari',
                              value: Rupiah.format(
                                app.averageNetPerDay.round(),
                                withSign: true,
                              ),
                              color: fc.forSign(app.averageNetPerDay.round()),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: Gap.lg),
                      Divider(color: fc.line),
                      const SizedBox(height: Gap.md),
                      Row(
                        children: [
                          Text(
                            'Grafik Perkembangan',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: cs.onSurface,
                            ),
                          ),
                          const Spacer(),
                          _LegendDot(color: fc.income, label: 'Masuk'),
                          const SizedBox(width: Gap.md),
                          _LegendDot(color: fc.expense, label: 'Keluar'),
                        ],
                      ),
                      const SizedBox(height: Gap.md),
                      SizedBox(
                        height: 170,
                        child: _DashboardTrendChart(
                          period: period,
                          transactions: app.periodTransactions,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Preview Target jika diaktifkan
            if (app.settings.goalsEnabled &&
                (app.settings.dailyIncomeTarget > 0 ||
                    app.settings.monthlyIncomeTarget > 0 ||
                    app.settings.monthlyExpenseLimit > 0 ||
                    app.settings.savingsTarget > 0)) ...[
              const SizedBox(height: Gap.xl),
              SectionHeader(
                title: 'Target Keuangan',
                actionLabel: 'Atur',
                onAction: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const GoalsScreen()),
                ),
              ),
              const SizedBox(height: Gap.sm),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Gap.page),
                child: _GoalsPreviewCard(app: app),
              ),
            ],

            // Riwayat Transaksi Terbaru
            const SizedBox(height: Gap.xl),
            SectionHeader(
              title: 'Transaksi Terbaru',
              actionLabel:
                  app.recentTransactions.isEmpty ? null : 'Lihat semua',
              onAction:
                  app.recentTransactions.isEmpty ? null : onSeeAllHistory,
            ),
            const SizedBox(height: Gap.sm),
            if (app.recentTransactions.isEmpty)
              EmptyState(
                icon: Icons.receipt_long_outlined,
                title: 'Belum ada transaksi',
                subtitle:
                    'Catat pemasukan atau pengeluaran pertama Anda dengan menekan tombol tambah di bawah.',
                action: FilledButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const TransactionFormScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Catat Sekarang'),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Gap.page),
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (var i = 0; i < app.recentTransactions.length; i++) ...[
                        if (i > 0) Divider(color: fc.line, indent: 72),
                        TransactionTile(
                          tx: app.recentTransactions[i],
                          showDate: true,
                          onTap: () => showTransactionDetailSheet(
                            context,
                            app.recentTransactions[i],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _HeroStat({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            color: Colors.white.withValues(alpha: 0.72),
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class _SnapshotBlock extends StatelessWidget {
  final String title;
  final Summary summary;
  const _SnapshotBlock({required this.title, required this.summary});

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                title,
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              Text(
                'Bersih ${Rupiah.format(summary.net, withSign: true)}',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: fc.forSign(summary.net),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: Gap.sm),
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(Icons.arrow_downward_rounded,
                        size: 14, color: fc.income),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        Rupiah.format(summary.income),
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: fc.income,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: Gap.md),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Icon(Icons.arrow_upward_rounded,
                        size: 14, color: fc.expense),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        Rupiah.format(summary.expense),
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: fc.expense,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _MiniMetric({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 12, color: context.fc.muted)),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(fontSize: 11.5, color: context.fc.muted)),
      ],
    );
  }
}

class _DashboardTrendChart extends StatelessWidget {
  final Period period;
  final List<TransactionModel> transactions;

  const _DashboardTrendChart({
    required this.period,
    required this.transactions,
  });

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    if (transactions.isEmpty) {
      return Center(
        child: Text(
          'Belum ada data pada periode ini',
          style: TextStyle(fontSize: 13, color: fc.muted),
        ),
      );
    }

    final useMonthly = period.range.dayCount > 45;
    final labels = <String>[];
    final incomes = <double>[];
    final expenses = <double>[];

    if (useMonthly) {
      final series =
          FinanceCalculator.monthlySeries(transactions, period.range);
      for (final m in series) {
        labels.add(DateFmt.shortMonth(m.date));
        incomes.add(m.summary.income.toDouble());
        expenses.add(m.summary.expense.toDouble());
      }
    } else {
      final series = FinanceCalculator.dailySeries(transactions, period.range);
      for (final d in series) {
        labels.add('${d.date.day}');
        incomes.add(d.income.toDouble());
        expenses.add(d.expense.toDouble());
      }
    }

    var maxY = 0.0;
    for (var i = 0; i < incomes.length; i++) {
      if (incomes[i] > maxY) maxY = incomes[i];
      if (expenses[i] > maxY) maxY = expenses[i];
    }
    if (maxY == 0) maxY = 100000;

    final step = labels.length <= 7
        ? 1
        : labels.length <= 15
            ? 2
            : (labels.length / 6).ceil();
    final barW = labels.length <= 7
        ? 8.0
        : labels.length <= 15
            ? 5.0
            : 3.0;

    return BarChart(
      BarChartData(
        maxY: maxY * 1.18,
        alignment: BarChartAlignment.spaceAround,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: maxY / 3,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: fc.line, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final kind = rodIndex == 0 ? 'Masuk' : 'Keluar';
              return BarTooltipItem(
                '$kind\n${Rupiah.format(rod.toY.round())}',
                const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              );
            },
          ),
        ),
        titlesData: FlTitlesData(
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 44,
              interval: maxY / 3,
              getTitlesWidget: (v, _) => Text(
                Rupiah.compact(v.round()),
                style: TextStyle(fontSize: 10.5, color: fc.muted),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 22,
              getTitlesWidget: (v, _) {
                final idx = v.toInt();
                if (idx < 0 || idx >= labels.length) {
                  return const SizedBox.shrink();
                }
                if (idx % step != 0 && idx != labels.length - 1) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    labels[idx],
                    style: TextStyle(fontSize: 10.5, color: fc.muted),
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < labels.length; i++)
            BarChartGroupData(
              x: i,
              barsSpace: 2,
              barRods: [
                BarChartRodData(
                  toY: incomes[i],
                  width: barW,
                  color: fc.income,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(3)),
                ),
                BarChartRodData(
                  toY: expenses[i],
                  width: barW,
                  color: fc.expense,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(3)),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _GoalsPreviewCard extends StatelessWidget {
  final AppState app;
  const _GoalsPreviewCard({required this.app});

  @override
  Widget build(BuildContext context) {
    final s = app.settings;
    final fc = context.fc;
    final rows = <Widget>[];

    void addRow(String title, GoalProgress p, {bool isLimit = false}) {
      final ratio = p.ratio.clamp(0.0, 1.0);
      final color = isLimit
          ? (p.ratio > 1.0 ? fc.expense : fc.income)
          : (p.reached ? fc.income : Theme.of(context).colorScheme.primary);
      rows.add(Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600)),
              ),
              Text(
                '${p.percent}%',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 6,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            isLimit
                ? (p.achieved > p.target
                    ? 'Melebihi batas ${Rupiah.format(p.achieved - p.target)}'
                    : 'Sisa kuota ${Rupiah.format(p.remaining)}')
                : (p.reached
                    ? 'Target tercapai!'
                    : 'Kurang ${Rupiah.format(p.remaining)}'),
            style: TextStyle(fontSize: 11.5, color: fc.muted),
          ),
        ],
      ));
    }

    if (s.dailyIncomeTarget > 0) {
      addRow('Target Pemasukan Harian',
          GoalProgress(s.dailyIncomeTarget, app.todaySummary.income));
    }
    if (s.monthlyIncomeTarget > 0) {
      addRow('Target Pemasukan Bulanan',
          GoalProgress(s.monthlyIncomeTarget, app.monthSummary.income));
    }
    if (s.monthlyExpenseLimit > 0) {
      addRow('Batas Pengeluaran Bulanan',
          GoalProgress(s.monthlyExpenseLimit, app.monthSummary.expense),
          isLimit: true);
    }
    if (s.savingsTarget > 0) {
      addRow('Target Tabungan',
          GoalProgress(s.savingsTarget, app.currentBalance < 0 ? 0 : app.currentBalance));
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Gap.lg),
        child: Column(
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) const SizedBox(height: Gap.md),
              rows[i],
            ],
          ],
        ),
      ),
    );
  }
}
