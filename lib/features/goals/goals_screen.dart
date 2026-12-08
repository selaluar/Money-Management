import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/category_icons.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/transaction.dart';
import '../../services/finance_calculator.dart';
import '../../state/app_state.dart';

class GoalsScreen extends StatelessWidget {
  const GoalsScreen({super.key});

  Future<void> _editGoalsDialog(BuildContext context, AppState app) async {
    final s = app.settings;
    final dailyCtrl = TextEditingController(
        text: s.dailyIncomeTarget > 0 ? Rupiah.group(s.dailyIncomeTarget) : '');
    final monthlyCtrl = TextEditingController(
        text: s.monthlyIncomeTarget > 0
            ? Rupiah.group(s.monthlyIncomeTarget)
            : '');
    final limitCtrl = TextEditingController(
        text: s.monthlyExpenseLimit > 0
            ? Rupiah.group(s.monthlyExpenseLimit)
            : '');
    final savingsCtrl = TextEditingController(
        text: s.savingsTarget > 0 ? Rupiah.group(s.savingsTarget) : '');

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          Gap.page,
          0,
          Gap.page,
          MediaQuery.of(ctx).viewInsets.bottom + Gap.xl,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Atur Target Keuangan',
                  style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                'Kosongkan kolom jika tidak ingin mengaktifkan target tertentu.',
                style: TextStyle(fontSize: 12.5, color: ctx.fc.muted),
              ),
              const SizedBox(height: Gap.lg),
              _RupiahField(
                  controller: dailyCtrl, label: 'Target Pendapatan Harian'),
              const SizedBox(height: Gap.md),
              _RupiahField(
                  controller: monthlyCtrl, label: 'Target Pendapatan Bulanan'),
              const SizedBox(height: Gap.md),
              _RupiahField(
                  controller: limitCtrl, label: 'Batas Pengeluaran Bulanan'),
              const SizedBox(height: Gap.md),
              _RupiahField(controller: savingsCtrl, label: 'Target Tabungan'),
              const SizedBox(height: Gap.xl),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () async {
                    await app.updateGoals(
                      enabled: true,
                      dailyIncome: Rupiah.parse(dailyCtrl.text) ?? 0,
                      monthlyIncome: Rupiah.parse(monthlyCtrl.text) ?? 0,
                      monthlyExpenseLimit: Rupiah.parse(limitCtrl.text) ?? 0,
                      savingsTarget: Rupiah.parse(savingsCtrl.text) ?? 0,
                    );
                    if (ctx.mounted) Navigator.pop(ctx, true);
                  },
                  child: const Text('Simpan Target'),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    dailyCtrl.dispose();
    monthlyCtrl.dispose();
    limitCtrl.dispose();
    savingsCtrl.dispose();

    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Target keuangan berhasil disimpan')),
      );
    }
  }

  Future<void> _editBudgetDialog(
    BuildContext context,
    AppState app, {
    int? initialCategoryId,
    int? initialAmount,
  }) async {
    final expenseCats = app.categoriesOf(TxType.expense);
    if (expenseCats.isEmpty) return;

    var selectedCatId = initialCategoryId ?? expenseCats.first.id!;
    final amountCtrl = TextEditingController(
      text: initialAmount != null && initialAmount > 0
          ? Rupiah.group(initialAmount)
          : '',
    );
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
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  initialCategoryId == null
                      ? 'Tambah Anggaran Kategori'
                      : 'Ubah Anggaran Kategori',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: Gap.lg),
                DropdownButtonFormField<int>(
                  initialValue: selectedCatId,
                  decoration: const InputDecoration(labelText: 'Kategori'),
                  items: [
                    for (final c in expenseCats)
                      DropdownMenuItem(value: c.id, child: Text(c.name)),
                  ],
                  onChanged: initialCategoryId != null
                      ? null
                      : (v) {
                          if (v != null) setSheet(() => selectedCatId = v);
                        },
                ),
                const SizedBox(height: Gap.md),
                TextFormField(
                  controller: amountCtrl,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    RupiahInputFormatter(),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Batas Anggaran Bulanan',
                    prefixText: 'Rp ',
                  ),
                  validator: (v) {
                    final n = Rupiah.parse(v ?? '');
                    if (n == null || n <= 0) {
                      return 'Masukkan nominal lebih dari Rp0';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: Gap.xl),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () async {
                      if (!(formKey.currentState?.validate() ?? false)) return;
                      final amount = Rupiah.parse(amountCtrl.text)!;
                      await app.saveBudget(selectedCatId, amount);
                      if (!app.settings.budgetsEnabled) {
                        await app.setBudgetsEnabled(true);
                      }
                      if (ctx.mounted) Navigator.pop(ctx, true);
                    },
                    child: const Text('Simpan Anggaran'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    amountCtrl.dispose();
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Anggaran kategori disimpan')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.settings;
    final fc = context.fc;

    return Scaffold(
      appBar: AppBar(title: const Text('Target & Anggaran')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.page, Gap.sm, Gap.page, 96),
        children: [
          // Bagian 1: Target Keuangan
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Target Keuangan'),
                  subtitle: const Text(
                    'Pantau target pendapatan, batas pengeluaran, dan tabungan',
                  ),
                  value: s.goalsEnabled,
                  onChanged: (v) async {
                    await app.updateGoals(
                      enabled: v,
                      dailyIncome: s.dailyIncomeTarget,
                      monthlyIncome: s.monthlyIncomeTarget,
                      monthlyExpenseLimit: s.monthlyExpenseLimit,
                      savingsTarget: s.savingsTarget,
                    );
                  },
                ),
                if (s.goalsEnabled) ...[
                  Divider(color: fc.line),
                  Padding(
                    padding: const EdgeInsets.all(Gap.lg),
                    child: Column(
                      children: [
                        if (s.dailyIncomeTarget == 0 &&
                            s.monthlyIncomeTarget == 0 &&
                            s.monthlyExpenseLimit == 0 &&
                            s.savingsTarget == 0)
                          Padding(
                            padding: const EdgeInsets.only(bottom: Gap.md),
                            child: Text(
                              'Belum ada nominal target yang diisi. Tekan tombol di bawah untuk mengatur target Anda.',
                              style: TextStyle(fontSize: 13, color: fc.muted),
                            ),
                          ),
                        if (s.dailyIncomeTarget > 0) ...[
                          _ProgressBlock(
                            title: 'Target Pendapatan Harian',
                            progress: GoalProgress(
                                s.dailyIncomeTarget, app.todaySummary.income),
                          ),
                          const SizedBox(height: Gap.lg),
                        ],
                        if (s.monthlyIncomeTarget > 0) ...[
                          _ProgressBlock(
                            title: 'Target Pendapatan Bulanan',
                            progress: GoalProgress(
                                s.monthlyIncomeTarget, app.monthSummary.income),
                          ),
                          const SizedBox(height: Gap.lg),
                        ],
                        if (s.monthlyExpenseLimit > 0) ...[
                          _ProgressBlock(
                            title: 'Batas Pengeluaran Bulanan',
                            progress: GoalProgress(s.monthlyExpenseLimit,
                                app.monthSummary.expense),
                            isLimit: true,
                          ),
                          const SizedBox(height: Gap.lg),
                        ],
                        if (s.savingsTarget > 0) ...[
                          _ProgressBlock(
                            title: 'Target Tabungan (Saldo)',
                            progress: GoalProgress(
                              s.savingsTarget,
                              app.currentBalance < 0 ? 0 : app.currentBalance,
                            ),
                          ),
                          const SizedBox(height: Gap.lg),
                        ],
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () => _editGoalsDialog(context, app),
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            label: const Text('Atur Nominal Target'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: Gap.xl),

          // Bagian 2: Anggaran per Kategori (Bulanan)
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Anggaran per Kategori'),
                  subtitle:
                      const Text('Batasi pengeluaran bulanan tiap kategori'),
                  value: s.budgetsEnabled,
                  onChanged: app.setBudgetsEnabled,
                ),
                if (s.budgetsEnabled) ...[
                  Divider(color: fc.line),
                  if (app.budgets.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(Gap.lg),
                      child: Text(
                        'Belum ada anggaran kategori. Tambahkan batas bulanan untuk kategori pengeluaran seperti Makanan atau Bensin.',
                        style: TextStyle(fontSize: 13, color: fc.muted),
                      ),
                    )
                  else
                    for (var i = 0; i < app.budgets.length; i++) ...[
                      if (i > 0) Divider(color: fc.line),
                      Padding(
                        padding: const EdgeInsets.all(Gap.lg),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Icon(
                                  CategoryIcons.of(app.budgets[i].categoryIcon),
                                  size: 19,
                                  color: fc.muted,
                                ),
                                const SizedBox(width: Gap.sm),
                                Expanded(
                                  child: Text(
                                    app.budgets[i].categoryName ?? 'Kategori',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon:
                                      const Icon(Icons.edit_outlined, size: 18),
                                  onPressed: () => _editBudgetDialog(
                                    context,
                                    app,
                                    initialCategoryId:
                                        app.budgets[i].categoryId,
                                    initialAmount: app.budgets[i].amount,
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: Icon(Icons.delete_outline_rounded,
                                      size: 18, color: fc.expense),
                                  onPressed: () => app
                                      .deleteBudget(app.budgets[i].categoryId),
                                ),
                              ],
                            ),
                            const SizedBox(height: Gap.xs),
                            _ProgressBlock(
                              title: '',
                              progress: GoalProgress(
                                app.budgets[i].amount,
                                app.monthExpenseByCategory[
                                        app.budgets[i].categoryId] ??
                                    0,
                              ),
                              isLimit: true,
                            ),
                          ],
                        ),
                      ),
                    ],
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        Gap.lg, 0, Gap.lg, Gap.lg),
                    child: SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => _editBudgetDialog(context, app),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Tambah Anggaran Kategori'),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RupiahField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  const _RupiahField({required this.controller, required this.label});

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        RupiahInputFormatter(),
      ],
      decoration: InputDecoration(
        labelText: label,
        prefixText: 'Rp ',
        hintText: '0',
      ),
    );
  }
}

class _ProgressBlock extends StatelessWidget {
  final String title;
  final GoalProgress progress;
  final bool isLimit;

  const _ProgressBlock({
    required this.title,
    required this.progress,
    this.isLimit = false,
  });

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    final cs = Theme.of(context).colorScheme;
    final over = isLimit && progress.achieved > progress.target;
    final color = isLimit
        ? (over
            ? fc.expense
            : progress.ratio >= 0.8
                ? const Color(0xFFD97706)
                : fc.income)
        : (progress.reached ? fc.income : cs.primary);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title.isNotEmpty) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                      fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                '${progress.percent}%',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
        ],
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: progress.ratio.clamp(0.0, 1.0),
            minHeight: 7,
            color: color,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text(
                '${Rupiah.format(progress.achieved)} / ${Rupiah.format(progress.target)}',
                style: TextStyle(
                  fontSize: 12,
                  color: fc.muted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            Text(
              isLimit
                  ? (over
                      ? 'Lebih ${Rupiah.format(progress.achieved - progress.target)}'
                      : 'Sisa ${Rupiah.format(progress.remaining)}')
                  : (progress.reached
                      ? 'Tercapai'
                      : 'Kurang ${Rupiah.format(progress.remaining)}'),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: over ? fc.expense : fc.muted,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
