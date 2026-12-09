import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/category_icons.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/wib_time.dart';
import '../../data/models/recurring_expense.dart';
import '../../data/models/transaction.dart';
import '../../state/app_state.dart';
import '../../widgets/empty_state.dart';

class RecurringExpensesScreen extends StatelessWidget {
  const RecurringExpensesScreen({super.key});

  Future<void> _confirmPayOne(
      BuildContext context, RecurringExpenseModel item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Catat pembayaran bulan ini?'),
        content: Text(
          'Pengeluaran "${item.name}" sebesar ${Rupiah.format(item.amount)} (${item.method}) akan dicatat ke riwayat pengeluaran dan mengurangi saldo utama.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Catat Bayar'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<AppState>().payRecurringExpense(item);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                '${item.name} (${Rupiah.format(item.amount)}) dicatat lunas bulan ini'),
          ),
        );
      }
    }
  }

  Future<void> _confirmPayAll(BuildContext context, AppState app) async {
    final count = app.unpaidRecurringCount;
    final total = app.unpaidMonthlyRecurring;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Catat semua tagihan belum dibayar?'),
        content: Text(
          '$count pengeluaran rutin dengan total ${Rupiah.format(total)} akan dicatat sekaligus ke transaksi pengeluaran bulan ini.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Catat Semua'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      final paid = await app.payAllUnpaidRecurring();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$paid pengeluaran rutin dicatat lunas')),
        );
      }
    }
  }

  Future<void> _confirmDelete(
      BuildContext context, RecurringExpenseModel item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus pengeluaran rutin?'),
        content: Text(
          '"${item.name}" akan dihapus dari daftar pengeluaran rutin bulanan. Transaksi yang sudah tercatat sebelumnya tidak ikut terhapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ctx.fc.expense,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<AppState>().deleteRecurringExpense(item.id!);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"${item.name}" dihapus')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fc = context.fc;
    final cs = Theme.of(context).colorScheme;
    final items = app.recurringExpenses;
    final monthName = DateFmt.monthYear(WibTime.now());

    return Scaffold(
      appBar: AppBar(title: const Text('Pengeluaran Rutin Bulanan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.page, Gap.sm, Gap.page, 96),
        children: [
          // Kartu Ringkasan Pengeluaran Tetap Bulanan
          Container(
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
                      'Total Rutin · $monthName',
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
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${items.where((r) => r.isActive).length} aktif',
                        style: const TextStyle(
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
                    Rupiah.format(app.totalMonthlyRecurring),
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: -0.5,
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
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Sudah Dibayar',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: Colors.white.withValues(alpha: 0.72),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              Rupiah.format(app.paidMonthlyRecurring),
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF6EE7B7),
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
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
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Sisa Bulan Ini',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: Colors.white.withValues(alpha: 0.72),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                Rupiah.format(app.unpaidMonthlyRecurring),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFFCA5A5),
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          if (app.unpaidRecurringCount > 1) ...[
            const SizedBox(height: Gap.md),
            OutlinedButton.icon(
              onPressed: () => _confirmPayAll(context, app),
              icon: const Icon(Icons.done_all_rounded, size: 18),
              label: Text(
                'Catat Semua Belum Dibayar (${app.unpaidRecurringCount})',
              ),
            ),
          ],
          const SizedBox(height: Gap.xl),

          if (items.isEmpty)
            EmptyState(
              icon: Icons.event_repeat_rounded,
              title: 'Belum ada pengeluaran rutin',
              subtitle:
                  'Tambahkan tagihan tetap bulanan seperti kos/kontrakan, listrik, WiFi, BPJS, atau cicilan agar mudah dipantau dan dicatat setiap bulan.',
              action: FilledButton.icon(
                onPressed: () => _openEditor(context),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Tambah Pengeluaran Rutin'),
              ),
            )
          else
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const SizedBox(height: Gap.md),
              _RecurringCard(
                item: items[i],
                onPay: () => _confirmPayOne(context, items[i]),
                onEdit: () => _openEditor(context, existing: items[i]),
                onDelete: () => _confirmDelete(context, items[i]),
                onToggleActive: (v) =>
                    app.toggleRecurringActive(items[i], v),
                cs: cs,
              ),
            ],
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah Rutin'),
      ),
    );
  }
}

class _RecurringCard extends StatelessWidget {
  final RecurringExpenseModel item;
  final VoidCallback onPay;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final ValueChanged<bool> onToggleActive;
  final ColorScheme cs;

  const _RecurringCard({
    required this.item,
    required this.onPay,
    required this.onEdit,
    required this.onDelete,
    required this.onToggleActive,
    required this.cs,
  });

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    final paid = item.isPaidThisMonth;
    final todayDay = WibTime.today().day;
    final overdue = item.isActive && !paid && todayDay > item.dueDay;

    final Color badgeBg;
    final Color badgeFg;
    final String badgeText;
    if (!item.isActive) {
      badgeBg = cs.surfaceContainerHighest;
      badgeFg = fc.muted;
      badgeText = 'Nonaktif';
    } else if (paid) {
      badgeBg = fc.incomeContainer;
      badgeFg = fc.income;
      badgeText = 'Lunas bulan ini';
    } else if (overdue) {
      badgeBg = fc.expenseContainer;
      badgeFg = fc.expense;
      badgeText = 'Jatuh tempo tgl ${item.dueDay}';
    } else {
      badgeBg = cs.primaryContainer;
      badgeFg = cs.onPrimaryContainer;
      badgeText = 'Tiap tgl ${item.dueDay}';
    }

    return Opacity(
      opacity: item.isActive ? 1.0 : 0.62,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(Gap.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: paid ? fc.incomeContainer : fc.expenseContainer,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Icon(
                      CategoryIcons.of(item.categoryIcon),
                      size: 20,
                      color: paid ? fc.income : fc.expense,
                    ),
                  ),
                  const SizedBox(width: Gap.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${item.categoryName ?? 'Tagihan'} · ${item.method}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12.5, color: fc.muted),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    padding: EdgeInsets.zero,
                    iconSize: 20,
                    onSelected: (v) {
                      if (v == 'edit') onEdit();
                      if (v == 'toggle') onToggleActive(!item.isActive);
                      if (v == 'delete') onDelete();
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(value: 'edit', child: Text('Ubah')),
                      PopupMenuItem(
                        value: 'toggle',
                        child: Text(item.isActive ? 'Nonaktifkan' : 'Aktifkan'),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text('Hapus', style: TextStyle(color: fc.expense)),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: Gap.md),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          Rupiah.format(item.amount),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: cs.onSurface,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: badgeBg,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            badgeText,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: badgeFg,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (item.isActive && !paid)
                    FilledButton.icon(
                      onPressed: onPay,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 42),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      icon: const Icon(Icons.check_rounded, size: 17),
                      label: const Text('Catat Bayar'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _openEditor(
  BuildContext context, {
  RecurringExpenseModel? existing,
}) async {
  final app = context.read<AppState>();
  final expenseCats = app.categoriesOf(TxType.expense);
  if (expenseCats.isEmpty) return;

  final nameCtrl = TextEditingController(text: existing?.name ?? '');
  final amountCtrl = TextEditingController(
    text: existing != null ? Rupiah.group(existing.amount) : '',
  );
  final noteCtrl = TextEditingController(text: existing?.note ?? '');

  // Default kategori ke "Tagihan bulanan" jika tersedia.
  final defaultCat = expenseCats
      .where((c) => c.name.toLowerCase().contains('tagihan'))
      .firstOrNull;
  var categoryId = existing?.categoryId ?? defaultCat?.id ?? expenseCats.first.id!;
  var dueDay = existing?.dueDay ?? 1;
  var method = existing?.method ?? 'Transfer Bank';
  var saving = false;
  final formKey = GlobalKey<FormState>();

  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => Padding(
        padding: EdgeInsets.fromLTRB(
          Gap.page,
          0,
          Gap.page,
          MediaQuery.of(ctx).viewInsets.bottom + Gap.xl,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  existing == null
                      ? 'Pengeluaran Rutin Baru'
                      : 'Ubah Pengeluaran Rutin',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: Gap.lg),
                TextFormField(
                  controller: nameCtrl,
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  maxLength: 45,
                  decoration: const InputDecoration(
                    labelText: 'Nama Pengeluaran',
                    hintText: 'Contoh: Bayar Kos, WiFi, Listrik, Cicilan',
                    counterText: '',
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Nama tidak boleh kosong'
                      : null,
                ),
                const SizedBox(height: Gap.md),
                TextFormField(
                  controller: amountCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    RupiahInputFormatter(),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Nominal Bulanan',
                    prefixText: 'Rp ',
                    hintText: '0',
                  ),
                  validator: (v) {
                    final n = Rupiah.parse(v ?? '');
                    if (n == null || n <= 0) {
                      return 'Masukkan nominal lebih dari Rp0';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: Gap.md),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: DropdownButtonFormField<int>(
                        initialValue: categoryId,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Kategori'),
                        items: [
                          for (final c in expenseCats)
                            DropdownMenuItem(
                              value: c.id,
                              child: Text(c.name,
                                  overflow: TextOverflow.ellipsis),
                            ),
                        ],
                        onChanged: (v) {
                          if (v != null) setSheet(() => categoryId = v);
                        },
                      ),
                    ),
                    const SizedBox(width: Gap.sm),
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<int>(
                        initialValue: dueDay,
                        decoration:
                            const InputDecoration(labelText: 'Tgl Jatuh Tempo'),
                        items: [
                          for (var d = 1; d <= 31; d++)
                            DropdownMenuItem(value: d, child: Text('Tgl $d')),
                        ],
                        onChanged: (v) {
                          if (v != null) setSheet(() => dueDay = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Gap.md),
                DropdownButtonFormField<String>(
                  initialValue: PaymentMethods.all.contains(method)
                      ? method
                      : PaymentMethods.all.first,
                  decoration:
                      const InputDecoration(labelText: 'Metode Pembayaran'),
                  items: [
                    for (final m in PaymentMethods.all)
                      DropdownMenuItem(value: m, child: Text(m)),
                  ],
                  onChanged: (v) {
                    if (v != null) setSheet(() => method = v);
                  },
                ),
                const SizedBox(height: Gap.md),
                TextFormField(
                  controller: noteCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  maxLength: 100,
                  decoration: const InputDecoration(
                    labelText: 'Catatan (Opsional)',
                    hintText: 'Contoh: No. ID pelanggan atau rekening tujuan',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: Gap.xl),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: saving
                        ? null
                        : () async {
                            if (!(formKey.currentState?.validate() ?? false)) {
                              return;
                            }
                            setSheet(() => saving = true);
                            final amount = Rupiah.parse(amountCtrl.text)!;
                            if (existing == null) {
                              await app.addRecurringExpense(
                                name: nameCtrl.text.trim(),
                                amount: amount,
                                categoryId: categoryId,
                                dueDay: dueDay,
                                method: method,
                                note: noteCtrl.text.trim(),
                              );
                            } else {
                              await app.updateRecurringExpense(
                                existing.copyWith(
                                  name: nameCtrl.text.trim(),
                                  amount: amount,
                                  categoryId: categoryId,
                                  dueDay: dueDay,
                                  method: method,
                                  note: noteCtrl.text.trim(),
                                ),
                              );
                            }
                            if (ctx.mounted) Navigator.pop(ctx, true);
                          },
                    child: Text(existing == null ? 'Simpan' : 'Simpan Perubahan'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  nameCtrl.dispose();
  amountCtrl.dispose();
  noteCtrl.dispose();

  if (saved == true && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(existing == null
            ? 'Pengeluaran rutin berhasil ditambahkan'
            : 'Pengeluaran rutin diperbarui'),
      ),
    );
  }
}
