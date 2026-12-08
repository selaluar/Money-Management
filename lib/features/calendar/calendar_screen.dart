import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/period.dart';
import '../../core/utils/wib_time.dart';
import '../../data/models/transaction.dart';
import '../../data/repositories/repositories.dart';
import '../../services/finance_calculator.dart';
import '../../state/app_state.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/transaction_detail_sheet.dart';
import '../../widgets/transaction_tile.dart';
import '../transactions/transaction_form_screen.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late DateTime _month;
  late DateTime _selectedDate;
  List<TransactionModel> _monthTxs = const [];
  Map<int, Summary> _daySummaries = const {};
  bool _loading = true;
  int _lastVersion = -1;

  @override
  void initState() {
    super.initState();
    final today = WibTime.today();
    _month = WibTime.wall(today.year, today.month, 1);
    _selectedDate = today;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ver = context.watch<AppState>().dataVersion;
    if (ver != _lastVersion) {
      _lastVersion = ver;
      _loadMonth();
    }
  }

  Future<void> _loadMonth() async {
    final app = context.read<AppState>();
    final days = WibTime.daysInMonth(_month.year, _month.month);
    final range = DateRange(
      WibTime.wall(_month.year, _month.month, 1),
      WibTime.wall(_month.year, _month.month, days),
    );
    final txs = await app.txRepo.query(TxQuery(
      startEpoch: range.startEpoch,
      endEpoch: range.endEpochExclusive,
    ));
    if (!mounted) return;
    setState(() {
      _monthTxs = txs;
      _daySummaries = FinanceCalculator.byDayNumber(txs);
      _loading = false;
    });
  }

  void _shiftMonth(int delta) {
    setState(() {
      _month = WibTime.wall(_month.year, _month.month + delta, 1);
      _selectedDate = _month;
      _loading = true;
    });
    _loadMonth();
  }

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    final cs = Theme.of(context).colorScheme;
    final today = WibTime.today();

    final daysInMonth = WibTime.daysInMonth(_month.year, _month.month);
    final firstWeekday = _month.weekday; // 1 = Senin .. 7 = Minggu
    final leadingBlanks = firstWeekday - 1;
    final totalCells = ((leadingBlanks + daysInMonth + 6) ~/ 7) * 7;

    final selectedDayNum = WibTime.dayNumberOfDate(_selectedDate);
    final selectedSummary = _daySummaries[selectedDayNum] ?? Summary.zero;
    final selectedTxs =
        _monthTxs.where((t) => t.dayNumber == selectedDayNum).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kalender Keuangan'),
        actions: [
          TextButton(
            onPressed: () {
              final t = WibTime.today();
              setState(() {
                _month = WibTime.wall(t.year, t.month, 1);
                _selectedDate = t;
                _loading = true;
              });
              _loadMonth();
            },
            child: const Text('Hari ini'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          // Navigasi Bulan
          Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: Gap.page, vertical: Gap.sm),
            child: Row(
              children: [
                IconButton(
                  onPressed: () => _shiftMonth(-1),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: Text(
                    DateFmt.monthYear(_month),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                IconButton(
                  onPressed: () => _shiftMonth(1),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
          ),

          // Kartu Kalender
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.page),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(Gap.md),
                child: Column(
                  children: [
                    Row(
                      children: [
                        for (final d in const [
                          'Sen',
                          'Sel',
                          'Rab',
                          'Kam',
                          'Jum',
                          'Sab',
                          'Min',
                        ])
                          Expanded(
                            child: Center(
                              child: Text(
                                d,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: Gap.sm),
                    if (_loading)
                      const Padding(
                        padding: EdgeInsets.all(Gap.xxl),
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: totalCells,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 7,
                          mainAxisSpacing: 4,
                          crossAxisSpacing: 4,
                          childAspectRatio: 0.92,
                        ),
                        itemBuilder: (_, index) {
                          final day = index - leadingBlanks + 1;
                          if (day < 1 || day > daysInMonth) {
                            return const SizedBox.shrink();
                          }
                          final cellDate =
                              WibTime.wall(_month.year, _month.month, day);
                          final isSelected =
                              WibTime.isSameDay(cellDate, _selectedDate);
                          final isToday = WibTime.isSameDay(cellDate, today);
                          final summary = _daySummaries[
                                  WibTime.dayNumberOfDate(cellDate)] ??
                              Summary.zero;

                          final Color dotColor;
                          if (summary.income > summary.expense) {
                            dotColor = fc.income;
                          } else if (summary.expense > summary.income) {
                            dotColor = fc.expense;
                          } else {
                            dotColor = fc.neutral.withValues(alpha: 0.45);
                          }

                          return Material(
                            color: isSelected
                                ? cs.primary
                                : isToday
                                    ? cs.primaryContainer
                                    : Colors.transparent,
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                              onTap: () =>
                                  setState(() => _selectedDate = cellDate),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    '$day',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: isSelected || isToday
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: isSelected
                                          ? cs.onPrimary
                                          : cs.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? cs.onPrimary
                                          : dotColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    const SizedBox(height: Gap.md),
                    Divider(color: fc.line),
                    const SizedBox(height: Gap.sm),
                    Wrap(
                      spacing: Gap.lg,
                      runSpacing: Gap.xs,
                      alignment: WrapAlignment.center,
                      children: [
                        _CalLegend(color: fc.income, label: 'Pemasukan > Pengeluaran'),
                        _CalLegend(color: fc.expense, label: 'Pengeluaran > Pemasukan'),
                        _CalLegend(
                            color: fc.neutral.withValues(alpha: 0.55),
                            label: 'Seimbang / Kosong'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: Gap.xl),

          // Ringkasan Tanggal Terpilih
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.page),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    DateFmt.full(_selectedDate),
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          TransactionFormScreen(initialDate: _selectedDate),
                    ),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Catat'),
                ),
              ],
            ),
          ),
          const SizedBox(height: Gap.sm),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.page),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(Gap.md),
                child: Row(
                  children: [
                    Expanded(
                      child: _DayMetric(
                        label: 'Pemasukan',
                        value: Rupiah.format(selectedSummary.income),
                        color: fc.income,
                      ),
                    ),
                    Expanded(
                      child: _DayMetric(
                        label: 'Pengeluaran',
                        value: Rupiah.format(selectedSummary.expense),
                        color: fc.expense,
                      ),
                    ),
                    Expanded(
                      child: _DayMetric(
                        label: 'Bersih',
                        value: Rupiah.format(selectedSummary.net, withSign: true),
                        color: fc.forSign(selectedSummary.net),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: Gap.md),

          if (selectedTxs.isEmpty)
            const EmptyState(
              icon: Icons.event_note_outlined,
              title: 'Tidak ada transaksi',
              subtitle: 'Belum ada pemasukan atau pengeluaran pada tanggal ini.',
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.page),
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (var i = 0; i < selectedTxs.length; i++) ...[
                      if (i > 0) Divider(color: fc.line, indent: 72),
                      TransactionTile(
                        tx: selectedTxs[i],
                        onTap: () => showTransactionDetailSheet(
                          context,
                          selectedTxs[i],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CalLegend extends StatelessWidget {
  final Color color;
  final String label;
  const _CalLegend({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(label, style: TextStyle(fontSize: 11, color: context.fc.muted)),
      ],
    );
  }
}

class _DayMetric extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _DayMetric({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 11.5, color: context.fc.muted)),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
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
