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
import '../calendar/calendar_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _searchCtrl = TextEditingController();
  TxType? _typeFilter;
  Set<int> _categoryIds = {};
  DateRange? _dateRange;
  List<TransactionModel> _items = const [];
  bool _loading = true;
  int _lastVersion = -1;

  bool get _hasFilters =>
      _typeFilter != null ||
      _categoryIds.isNotEmpty ||
      _dateRange != null ||
      _searchCtrl.text.trim().isNotEmpty;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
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
    final list = await app.txRepo.query(TxQuery(
      startEpoch: _dateRange?.startEpoch,
      endEpoch: _dateRange?.endEpochExclusive,
      type: _typeFilter,
      categoryIds: _categoryIds.isEmpty ? null : _categoryIds,
      search: _searchCtrl.text.trim(),
    ));
    if (!mounted) return;
    setState(() {
      _items = list;
      _loading = false;
    });
  }

  void _resetFilters() {
    _searchCtrl.clear();
    setState(() {
      _typeFilter = null;
      _categoryIds = {};
      _dateRange = null;
    });
    _load();
  }

  Future<void> _pickDateRange() async {
    final now = WibTime.today();
    final initial = _dateRange ??
        DateRange(WibTime.wall(now.year, now.month, 1), now);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2015, 1, 1),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: DateTimeRange(
        start: DateTime(
            initial.start.year, initial.start.month, initial.start.day),
        end: DateTime(initial.end.year, initial.end.month, initial.end.day),
      ),
      locale: const Locale('id', 'ID'),
      helpText: 'Filter Rentang Tanggal',
      saveText: 'Terapkan',
      cancelText: 'Batal',
    );
    if (picked == null) return;
    setState(() {
      _dateRange = DateRange(
        WibTime.wall(picked.start.year, picked.start.month, picked.start.day),
        WibTime.wall(picked.end.year, picked.end.month, picked.end.day),
      );
    });
    _load();
  }

  Future<void> _pickCategories() async {
    final app = context.read<AppState>();
    final cats = _typeFilter == null
        ? app.categories
        : app.categoriesOf(_typeFilter!);
    final temp = Set<int>.from(_categoryIds);

    final applied = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('Filter Kategori',
                        style: Theme.of(ctx).textTheme.titleLarge),
                    const Spacer(),
                    if (temp.isNotEmpty)
                      TextButton(
                        onPressed: () => setSheet(() => temp.clear()),
                        child: const Text('Reset'),
                      ),
                  ],
                ),
                const SizedBox(height: Gap.md),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(ctx).size.height * 0.45,
                  ),
                  child: SingleChildScrollView(
                    child: Wrap(
                      spacing: Gap.sm,
                      runSpacing: Gap.sm,
                      children: [
                        for (final c in cats)
                          FilterChip(
                            label: Text(c.name),
                            selected: temp.contains(c.id),
                            onSelected: (v) => setSheet(() {
                              if (v) {
                                temp.add(c.id!);
                              } else {
                                temp.remove(c.id);
                              }
                            }),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: Gap.lg),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Terapkan Filter'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (applied == true) {
      setState(() => _categoryIds = temp);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    final cs = Theme.of(context).colorScheme;
    final totalSummary = FinanceCalculator.summarize(_items);

    // Kelompokkan transaksi berdasarkan hari WIB (urutan terbaru ke terlama)
    final grouped = <int, List<TransactionModel>>{};
    for (final tx in _items) {
      grouped.putIfAbsent(tx.dayNumber, () => []).add(tx);
    }
    final dayKeys = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat Transaksi'),
        actions: [
          IconButton(
            tooltip: 'Kalender Keuangan',
            icon: const Icon(Icons.calendar_month_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const CalendarScreen()),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.page, Gap.xs, Gap.page, Gap.sm),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => _load(),
              decoration: InputDecoration(
                hintText: 'Cari kategori, catatan, metode, nominal...',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          _load();
                        },
                      )
                    : null,
              ),
            ),
          ),

          // Filter Chips Bar
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: Gap.page),
              children: [
                _FilterPill(
                  label: 'Semua',
                  active: _typeFilter == null,
                  onTap: () {
                    setState(() => _typeFilter = null);
                    _load();
                  },
                ),
                const SizedBox(width: Gap.sm),
                _FilterPill(
                  label: 'Pemasukan',
                  active: _typeFilter == TxType.income,
                  activeColor: fc.income,
                  onTap: () {
                    setState(() {
                      _typeFilter =
                          _typeFilter == TxType.income ? null : TxType.income;
                    });
                    _load();
                  },
                ),
                const SizedBox(width: Gap.sm),
                _FilterPill(
                  label: 'Pengeluaran',
                  active: _typeFilter == TxType.expense,
                  activeColor: fc.expense,
                  onTap: () {
                    setState(() {
                      _typeFilter = _typeFilter == TxType.expense
                          ? null
                          : TxType.expense;
                    });
                    _load();
                  },
                ),
                const SizedBox(width: Gap.sm),
                _FilterPill(
                  icon: Icons.category_outlined,
                  label: _categoryIds.isEmpty
                      ? 'Kategori'
                      : 'Kategori (${_categoryIds.length})',
                  active: _categoryIds.isNotEmpty,
                  onTap: _pickCategories,
                ),
                const SizedBox(width: Gap.sm),
                _FilterPill(
                  icon: Icons.date_range_rounded,
                  label: _dateRange == null
                      ? 'Tanggal'
                      : DateFmt.range(_dateRange!.start, _dateRange!.end),
                  active: _dateRange != null,
                  onTap: _pickDateRange,
                ),
                if (_hasFilters) ...[
                  const SizedBox(width: Gap.sm),
                  TextButton(
                    onPressed: _resetFilters,
                    child: const Text('Reset'),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: Gap.sm),

          // Ringkasan hasil filter
          if (_items.isNotEmpty)
            Container(
              margin: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.sm),
              padding: const EdgeInsets.symmetric(
                  horizontal: Gap.md, vertical: Gap.sm),
              decoration: BoxDecoration(
                color: cs.surface,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: fc.line),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${_items.length} transaksi',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: fc.muted,
                      ),
                    ),
                  ),
                  Text(
                    'Bersih ${Rupiah.format(totalSummary.net, withSign: true)}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: fc.forSign(totalSummary.net),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),

          // Daftar transaksi terkelompok per tanggal
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                : _items.isEmpty
                    ? EmptyState(
                        icon: _hasFilters
                            ? Icons.filter_list_off_rounded
                            : Icons.receipt_long_outlined,
                        title: _hasFilters
                            ? 'Transaksi tidak ditemukan'
                            : 'Belum ada riwayat transaksi',
                        subtitle: _hasFilters
                            ? 'Coba ubah kata kunci pencarian atau hapus filter yang aktif.'
                            : 'Semua transaksi yang Anda catat akan tersusun rapi berdasarkan tanggal di sini.',
                        action: _hasFilters
                            ? OutlinedButton(
                                onPressed: _resetFilters,
                                child: const Text('Hapus Filter'),
                              )
                            : null,
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 96),
                        itemCount: dayKeys.length,
                        itemBuilder: (context, idx) {
                          final dayNum = dayKeys[idx];
                          final dayTxs = grouped[dayNum]!;
                          final date = WibTime.dateOfDayNumber(dayNum);
                          final daySum = FinanceCalculator.summarize(dayTxs);

                          return Padding(
                            padding: const EdgeInsets.fromLTRB(
                                Gap.page, Gap.sm, Gap.page, Gap.sm),
                            child: Card(
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    color: cs.surfaceContainerLow,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: Gap.lg,
                                      vertical: Gap.sm + 2,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                DateFmt.full(date),
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                            Text(
                                              Rupiah.format(daySum.net,
                                                  withSign: true),
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: fc.forSign(daySum.net),
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures()
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Row(
                                          children: [
                                            Text(
                                              'Masuk ${Rupiah.format(daySum.income)}',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                color: fc.income,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            Text(
                                              '  ·  ',
                                              style: TextStyle(
                                                  fontSize: 11.5,
                                                  color: fc.muted),
                                            ),
                                            Text(
                                              'Keluar ${Rupiah.format(daySum.expense)}',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                color: fc.expense,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  Divider(color: fc.line),
                                  for (var i = 0; i < dayTxs.length; i++) ...[
                                    if (i > 0) Divider(color: fc.line, indent: 72),
                                    TransactionTile(
                                      tx: dayTxs[i],
                                      onTap: () => showTransactionDetailSheet(
                                        context,
                                        dayTxs[i],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool active;
  final Color? activeColor;
  final VoidCallback onTap;

  const _FilterPill({
    required this.label,
    this.icon,
    required this.active,
    this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bg = active ? (activeColor ?? cs.primary) : cs.surface;
    final fg = active
        ? (activeColor != null ? Colors.white : cs.onPrimary)
        : cs.onSurface;
    return Material(
      color: bg,
      shape: StadiumBorder(
        side: BorderSide(color: active ? bg : cs.outline),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 15, color: fg),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
