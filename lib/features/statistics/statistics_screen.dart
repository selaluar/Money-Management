import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/category_icons.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/period.dart';
import '../../core/utils/wib_time.dart';
import '../../data/models/transaction.dart';
import '../../data/repositories/repositories.dart';
import '../../services/export_service.dart';
import '../../services/finance_calculator.dart';
import '../../state/app_state.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/period_selector.dart';

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  Period _period = Period.of(PeriodType.thisMonth);
  List<TransactionModel> _txs = const [];
  List<TransactionModel> _prevTxs = const [];
  List<TransactionModel> _sixMonthTxs = const [];
  late DateRange _sixMonthRange;
  bool _loading = true;
  int _lastVersion = -1;

  static const _piePalette = <Color>[
    Color(0xFF14284B),
    Color(0xFFD23F3F),
    Color(0xFF2E6B9E),
    Color(0xFFD97706),
    Color(0xFF0F766E),
    Color(0xFF6D4C9E),
    Color(0xFF4B5563),
  ];

  @override
  void initState() {
    super.initState();
    _sixMonthRange = _buildSixMonthRange();
  }

  DateRange _buildSixMonthRange() {
    final now = WibTime.today();
    final start = WibTime.wall(now.year, now.month - 5, 1);
    final end = WibTime.wall(
        now.year, now.month, WibTime.daysInMonth(now.year, now.month));
    return DateRange(start, end);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ver = context.watch<AppState>().dataVersion;
    if (ver != _lastVersion) {
      _lastVersion = ver;
      _load();
    }
  }

  Future<void> _load() async {
    final app = context.read<AppState>();
    if (_period.type != PeriodType.custom) {
      _period = Period.of(_period.type);
    }
    _sixMonthRange = _buildSixMonthRange();
    final prevRange = _period.previousRange();

    final results = await Future.wait([
      app.txRepo.query(TxQuery(
        startEpoch: _period.range.startEpoch,
        endEpoch: _period.range.endEpochExclusive,
      )),
      app.txRepo.query(TxQuery(
        startEpoch: prevRange.startEpoch,
        endEpoch: prevRange.endEpochExclusive,
      )),
      app.txRepo.query(TxQuery(
        startEpoch: _sixMonthRange.startEpoch,
        endEpoch: _sixMonthRange.endEpochExclusive,
      )),
    ]);

    if (!mounted) return;
    setState(() {
      _txs = results[0];
      _prevTxs = results[1];
      _sixMonthTxs = results[2];
      _loading = false;
    });
  }

  Future<void> _changePeriod(PeriodType type, {DateRange? custom}) async {
    setState(() {
      _period = Period.of(type, custom: custom);
      _loading = true;
    });
    await _load();
  }

  Future<void> _exportReport(String format) async {
    try {
      final app = context.read<AppState>();
      final file = format == 'csv'
          ? await ExportService.writeCsvFile(_txs, label: _period.type.name)
          : await ExportService.writePdfReport(
              transactions: _txs,
              range: _period.range,
              currentBalance: app.currentBalance,
              initialBalance: app.settings.initialBalance,
            );
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          subject: 'Laporan Keuangan MoneyDaily',
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengekspor laporan: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    final cs = Theme.of(context).colorScheme;

    final current = FinanceCalculator.summarize(_txs);
    final prev = FinanceCalculator.summarize(_prevTxs);
    final days = _period.range.dayCount;

    final avgIncome = FinanceCalculator.averagePerDay(current.income, days);
    final avgExpense = FinanceCalculator.averagePerDay(current.expense, days);
    final avgNet = FinanceCalculator.averageNetPerDay(current, days);
    final bestDay = FinanceCalculator.bestIncomeDay(_txs);
    final incomeDays = FinanceCalculator.incomeDaysCount(_txs);
    final expenseCats = FinanceCalculator.categoryTotals(_txs, TxType.expense);
    final topExpenseCat = expenseCats.isNotEmpty ? expenseCats.first : null;

    final dailySeries = FinanceCalculator.dailySeries(_txs, _period.range);
    final monthlySeries =
        FinanceCalculator.monthlySeries(_sixMonthTxs, _sixMonthRange);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan & Statistik'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Ekspor Laporan',
            icon: const Icon(Icons.ios_share_rounded),
            onSelected: _exportReport,
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'pdf', child: Text('Ekspor Laporan PDF')),
              PopupMenuItem(value: 'csv', child: Text('Ekspor Data CSV')),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(top: Gap.sm, bottom: 96),
        children: [
          PeriodSelector(selected: _period, onChanged: _changePeriod),
          const SizedBox(height: Gap.md),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(Gap.xxxl),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (_txs.isEmpty && _sixMonthTxs.isEmpty)
            const EmptyState(
              icon: Icons.bar_chart_rounded,
              title: 'Belum ada data statistik',
              subtitle:
                  'Catat transaksi terlebih dahulu agar grafik dan analisis keuangan otomatis muncul di sini.',
            )
          else ...[
            // 1. Perbandingan dengan periode sebelumnya
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.page),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(Gap.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Perbandingan Periode',
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${DateFmt.range(_period.range.start, _period.range.end)} vs periode sebelumnya',
                        style: TextStyle(fontSize: 12, color: fc.muted),
                      ),
                      const SizedBox(height: Gap.md),
                      _CompareRow(
                        label: 'Pemasukan',
                        current: current.income,
                        previous: prev.income,
                        color: fc.income,
                        goodWhenUp: true,
                      ),
                      const SizedBox(height: Gap.sm),
                      _CompareRow(
                        label: 'Pengeluaran',
                        current: current.expense,
                        previous: prev.expense,
                        color: fc.expense,
                        goodWhenUp: false,
                      ),
                      const SizedBox(height: Gap.sm),
                      Divider(color: fc.line),
                      const SizedBox(height: Gap.sm),
                      _CompareRow(
                        label: 'Pendapatan Bersih',
                        current: current.net,
                        previous: prev.net,
                        color: fc.forSign(current.net),
                        goodWhenUp: true,
                        signed: true,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: Gap.lg),

            // 2. Ringkasan Insights
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.page),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(Gap.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Ringkasan Analisis',
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: Gap.md),
                      Row(
                        children: [
                          Expanded(
                            child: _InsightItem(
                              label: 'Rata-rata Masuk/Hari',
                              value: Rupiah.format(avgIncome.round()),
                              color: fc.income,
                            ),
                          ),
                          const SizedBox(width: Gap.sm),
                          Expanded(
                            child: _InsightItem(
                              label: 'Rata-rata Keluar/Hari',
                              value: Rupiah.format(avgExpense.round()),
                              color: fc.expense,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: Gap.md),
                      Row(
                        children: [
                          Expanded(
                            child: _InsightItem(
                              label: 'Rata-rata Bersih/Hari',
                              value: Rupiah.format(avgNet.round(),
                                  withSign: true),
                              color: fc.forSign(avgNet.round()),
                            ),
                          ),
                          const SizedBox(width: Gap.sm),
                          Expanded(
                            child: _InsightItem(
                              label: 'Hari Berpemasukan',
                              value: '$incomeDays dari $days hari',
                              color: cs.onSurface,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: Gap.md),
                      Divider(color: fc.line),
                      const SizedBox(height: Gap.md),
                      _InsightRow(
                        icon: Icons.emoji_events_outlined,
                        label: 'Hari Pemasukan Tertinggi',
                        value: bestDay == null
                            ? 'Belum ada pemasukan'
                            : '${DateFmt.dayMonthYear(bestDay.date)} (${Rupiah.format(bestDay.income)})',
                      ),
                      const SizedBox(height: Gap.sm),
                      _InsightRow(
                        icon: Icons.pie_chart_outline_rounded,
                        label: 'Pengeluaran Terbesar',
                        value: topExpenseCat == null
                            ? 'Belum ada pengeluaran'
                            : '${topExpenseCat.name} (${Rupiah.format(topExpenseCat.total)})',
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: Gap.lg),

            // 3. Grafik Pemasukan & Pengeluaran Harian
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.page),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(Gap.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pemasukan & Pengeluaran Harian',
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: Gap.md),
                      SizedBox(
                        height: 190,
                        child: _DailyBarChart(series: dailySeries),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: Gap.lg),

            // 4. Grafik Tren Pendapatan Bersih
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.page),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(Gap.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tren Pendapatan Bersih',
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: Gap.md),
                      SizedBox(
                        height: 190,
                        child: _NetTrendLineChart(series: dailySeries),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: Gap.lg),

            // 5. Grafik Perbandingan Bulanan (6 Bulan Terakhir)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.page),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(Gap.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Perbandingan Bulanan (6 Bulan Terakhir)',
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: Gap.md),
                      SizedBox(
                        height: 190,
                        child: _MonthlyBarChart(series: monthlySeries),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: Gap.lg),

            // 6. Diagram Pengeluaran per Kategori
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.page),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(Gap.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pengeluaran per Kategori',
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: Gap.md),
                      if (expenseCats.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: Gap.lg),
                          child: Center(
                            child: Text(
                              'Belum ada pengeluaran pada periode ini',
                              style: TextStyle(fontSize: 13, color: fc.muted),
                            ),
                          ),
                        )
                      else ...[
                        SizedBox(
                          height: 190,
                          child: PieChart(
                            PieChartData(
                              sectionsSpace: 2,
                              centerSpaceRadius: 48,
                              sections: [
                                for (var i = 0; i < expenseCats.length; i++)
                                  PieChartSectionData(
                                    value: expenseCats[i].total.toDouble(),
                                    color: _piePalette[i % _piePalette.length],
                                    radius: 36,
                                    title: expenseCats[i].share >= 0.08
                                        ? '${(expenseCats[i].share * 100).round()}%'
                                        : '',
                                    titleStyle: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: Gap.lg),
                        for (var i = 0; i < expenseCats.length; i++) ...[
                          if (i > 0) const SizedBox(height: Gap.sm + 2),
                          _CategoryBreakdownRow(
                            item: expenseCats[i],
                            color: _piePalette[i % _piePalette.length],
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CompareRow extends StatelessWidget {
  final String label;
  final int current;
  final int previous;
  final Color color;
  final bool goodWhenUp;
  final bool signed;

  const _CompareRow({
    required this.label,
    required this.current,
    required this.previous,
    required this.color,
    required this.goodWhenUp,
    this.signed = false,
  });

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    final pct = FinanceCalculator.percentChange(current, previous);
    String badgeText;
    Color badgeColor;
    if (pct == null) {
      badgeText = previous == 0 && current == 0 ? '0%' : 'Baru';
      badgeColor = fc.muted;
    } else {
      final isUp = pct >= 0;
      final isGood = goodWhenUp ? isUp : !isUp;
      badgeColor = pct == 0 ? fc.muted : (isGood ? fc.income : fc.expense);
      badgeText = '${isUp ? '+' : ''}${pct.toStringAsFixed(0)}%';
    }

    return Row(
      children: [
        Expanded(
          child: Text(label, style: TextStyle(fontSize: 13.5, color: fc.muted)),
        ),
        Text(
          Rupiah.format(current, withSign: signed),
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(width: Gap.sm),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: badgeColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            badgeText,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: badgeColor,
            ),
          ),
        ),
      ],
    );
  }
}

class _InsightItem extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _InsightItem({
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
              fontSize: 14.5,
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

class _InsightRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _InsightRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: context.fc.muted),
        const SizedBox(width: Gap.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: TextStyle(fontSize: 12, color: context.fc.muted)),
              Text(value,
                  style: const TextStyle(
                      fontSize: 13.5, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ],
    );
  }
}

class _DailyBarChart extends StatelessWidget {
  final List<DaySummary> series;
  const _DailyBarChart({required this.series});

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    // Batasi tampilan maksimal 31 hari terakhir pada chart harian agar rapi.
    final data =
        series.length > 31 ? series.sublist(series.length - 31) : series;
    var maxY = 0.0;
    for (final d in data) {
      if (d.income > maxY) maxY = d.income.toDouble();
      if (d.expense > maxY) maxY = d.expense.toDouble();
    }
    if (maxY == 0) {
      return Center(
        child: Text('Tidak ada transaksi pada periode ini',
            style: TextStyle(fontSize: 13, color: fc.muted)),
      );
    }

    final step = data.length <= 7
        ? 1
        : data.length <= 15
            ? 2
            : (data.length / 6).ceil();
    final barW = data.length <= 7
        ? 8.0
        : data.length <= 15
            ? 5.0
            : 3.0;

    return BarChart(
      BarChartData(
        maxY: maxY * 1.18,
        alignment: BarChartAlignment.spaceAround,
        borderData: FlBorderData(show: false),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: maxY / 3,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: fc.line, strokeWidth: 1),
        ),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (group, idx, rod, rodIdx) {
              final d = data[group.x];
              return BarTooltipItem(
                '${DateFmt.dayMonth(d.date)}\n${rodIdx == 0 ? 'Masuk' : 'Keluar'}: ${Rupiah.format(rod.toY.round())}',
                const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600),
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
                final i = v.toInt();
                if (i < 0 || i >= data.length) return const SizedBox.shrink();
                if (i % step != 0 && i != data.length - 1) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '${data[i].date.day}',
                    style: TextStyle(fontSize: 10.5, color: fc.muted),
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < data.length; i++)
            BarChartGroupData(
              x: i,
              barsSpace: 2,
              barRods: [
                BarChartRodData(
                  toY: data[i].income.toDouble(),
                  width: barW,
                  color: fc.income,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(3)),
                ),
                BarChartRodData(
                  toY: data[i].expense.toDouble(),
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

class _NetTrendLineChart extends StatelessWidget {
  final List<DaySummary> series;
  const _NetTrendLineChart({required this.series});

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    final cs = Theme.of(context).colorScheme;
    final data =
        series.length > 31 ? series.sublist(series.length - 31) : series;
    if (data.every((d) => d.net == 0)) {
      return Center(
        child: Text('Belum ada perubahan pendapatan bersih',
            style: TextStyle(fontSize: 13, color: fc.muted)),
      );
    }

    var minY = 0.0, maxY = 0.0;
    for (final d in data) {
      if (d.net < minY) minY = d.net.toDouble();
      if (d.net > maxY) maxY = d.net.toDouble();
    }
    final span = (maxY - minY) == 0 ? 100000.0 : (maxY - minY);
    final step = data.length <= 7
        ? 1
        : data.length <= 15
            ? 2
            : (data.length / 6).ceil();

    return LineChart(
      LineChartData(
        minY: minY - span * 0.15,
        maxY: maxY + span * 0.15,
        borderData: FlBorderData(show: false),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (v) => FlLine(
            color: v == 0 ? fc.muted.withValues(alpha: 0.4) : fc.line,
            strokeWidth: v == 0 ? 1.2 : 1,
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (spots) => [
              for (final s in spots)
                LineTooltipItem(
                  '${DateFmt.dayMonth(data[s.x.toInt()].date)}\n${Rupiah.format(s.y.round(), withSign: true)}',
                  const TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600),
                ),
            ],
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
              reservedSize: 48,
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
              interval: 1,
              getTitlesWidget: (v, _) {
                final i = v.toInt();
                if (i < 0 || i >= data.length) return const SizedBox.shrink();
                if (i % step != 0 && i != data.length - 1) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '${data[i].date.day}',
                    style: TextStyle(fontSize: 10.5, color: fc.muted),
                  ),
                );
              },
            ),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: [
              for (var i = 0; i < data.length; i++)
                FlSpot(i.toDouble(), data[i].net.toDouble()),
            ],
            isCurved: data.length > 2,
            curveSmoothness: 0.25,
            color: cs.primary,
            barWidth: 2.5,
            dotData: FlDotData(show: data.length <= 12),
            belowBarData: BarAreaData(
              show: true,
              color: cs.primary.withValues(alpha: 0.08),
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthlyBarChart extends StatelessWidget {
  final List<MonthSummary> series;
  const _MonthlyBarChart({required this.series});

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    var maxY = 0.0;
    for (final m in series) {
      if (m.summary.income > maxY) maxY = m.summary.income.toDouble();
      if (m.summary.expense > maxY) maxY = m.summary.expense.toDouble();
    }
    if (maxY == 0) {
      return Center(
        child: Text('Belum ada data 6 bulan terakhir',
            style: TextStyle(fontSize: 13, color: fc.muted)),
      );
    }

    return BarChart(
      BarChartData(
        maxY: maxY * 1.18,
        alignment: BarChartAlignment.spaceAround,
        borderData: FlBorderData(show: false),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: maxY / 3,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: fc.line, strokeWidth: 1),
        ),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (group, idx, rod, rodIdx) {
              final m = series[group.x];
              return BarTooltipItem(
                '${DateFmt.monthYear(m.date)}\n${rodIdx == 0 ? 'Masuk' : 'Keluar'}: ${Rupiah.format(rod.toY.round())}',
                const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600),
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
                final i = v.toInt();
                if (i < 0 || i >= series.length) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    DateFmt.shortMonth(series[i].date),
                    style: TextStyle(fontSize: 11, color: fc.muted),
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < series.length; i++)
            BarChartGroupData(
              x: i,
              barsSpace: 4,
              barRods: [
                BarChartRodData(
                  toY: series[i].summary.income.toDouble(),
                  width: 10,
                  color: fc.income,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(3)),
                ),
                BarChartRodData(
                  toY: series[i].summary.expense.toDouble(),
                  width: 10,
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

class _CategoryBreakdownRow extends StatelessWidget {
  final CategoryTotal item;
  final Color color;
  const _CategoryBreakdownRow({required this.item, required this.color});

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(CategoryIcons.of(item.icon), size: 17, color: color),
        ),
        const SizedBox(width: Gap.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                  Text(
                    Rupiah.format(item.total),
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: item.share.clamp(0.0, 1.0),
                        minHeight: 5,
                        color: color,
                      ),
                    ),
                  ),
                  const SizedBox(width: Gap.sm),
                  Text(
                    '${(item.share * 100).toStringAsFixed(1)}%',
                    style: TextStyle(fontSize: 11.5, color: fc.muted),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
