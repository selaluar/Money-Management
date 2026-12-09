import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/category_icons.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/wib_time.dart';
import '../../data/models/savings.dart';
import '../../state/app_state.dart';
import '../../widgets/empty_state.dart';

const _savingsIcons = <String>[
  'savings',
  'salary',
  'home',
  'travel',
  'education',
  'health',
  'family',
  'gift',
  'invest',
  'business',
  'shopping',
  'other',
];

class SavingsScreen extends StatelessWidget {
  const SavingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fc = context.fc;
    final accounts = app.savingsAccounts;

    return Scaffold(
      appBar: AppBar(title: const Text('Rekening Tabungan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.page, Gap.sm, Gap.page, 96),
        children: [
          // Kartu Total Tabungan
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
                      'Total Tabungan',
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
                        '${accounts.length} rekening',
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
                    Rupiah.format(app.totalSavingsBalance),
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: -0.5,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(height: Gap.sm),
                Row(
                  children: [
                    Icon(
                      Icons.shield_outlined,
                      size: 14,
                      color: Colors.white.withValues(alpha: 0.75),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Terpisah dari saldo utama, pemasukan & pengeluaran harian',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.white.withValues(alpha: 0.75),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: Gap.xl),

          if (accounts.isEmpty)
            EmptyState(
              icon: Icons.savings_outlined,
              title: 'Belum ada rekening tabungan',
              subtitle:
                  'Buat rekening tabungan terpisah seperti Dana Darurat, Tabungan Bank, atau Target Barang tanpa mengganggu catatan harian Anda.',
              action: FilledButton.icon(
                onPressed: () => _openAccountEditor(context),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Buat Rekening Tabungan'),
              ),
            )
          else
            for (var i = 0; i < accounts.length; i++) ...[
              if (i > 0) const SizedBox(height: Gap.md),
              _SavingsAccountCard(
                account: accounts[i],
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => SavingsAccountDetailScreen(
                      accountId: accounts[i].id!,
                    ),
                  ),
                ),
                onDeposit: () => _openEntrySheet(
                  context,
                  accounts[i],
                  SavingsEntryKind.deposit,
                ),
                onWithdraw: () => _openEntrySheet(
                  context,
                  accounts[i],
                  SavingsEntryKind.withdraw,
                ),
              ),
            ],
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openAccountEditor(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Rekening Baru'),
      ),
    );
  }
}

class _SavingsAccountCard extends StatelessWidget {
  final SavingsAccountModel account;
  final VoidCallback onTap;
  final VoidCallback onDeposit;
  final VoidCallback onWithdraw;

  const _SavingsAccountCard({
    required this.account,
    required this.onTap,
    required this.onDeposit,
    required this.onWithdraw,
  });

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    final cs = Theme.of(context).colorScheme;
    final hasTarget = account.targetAmount > 0;
    final reached = hasTarget && account.balance >= account.targetAmount;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(Gap.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: cs.primaryContainer,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Icon(
                      CategoryIcons.of(account.icon),
                      color: cs.onPrimaryContainer,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: Gap.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          account.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        if (account.bankOrPlace.isNotEmpty)
                          Text(
                            account.bankOrPlace,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, color: fc.muted),
                          ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: fc.muted),
                ],
              ),
              const SizedBox(height: Gap.md),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  Rupiah.format(account.balance),
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: cs.onSurface,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              if (hasTarget) ...[
                const SizedBox(height: Gap.sm),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: account.targetRatio.clamp(0.0, 1.0),
                    minHeight: 6,
                    color: reached ? fc.income : cs.primary,
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Target ${Rupiah.format(account.targetAmount)} (${account.targetPercent}%)',
                        style: TextStyle(fontSize: 12, color: fc.muted),
                      ),
                    ),
                    Text(
                      reached
                          ? 'Tercapai'
                          : 'Kurang ${Rupiah.format(account.targetRemaining)}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: reached ? fc.income : fc.muted,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: Gap.md),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onDeposit,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        foregroundColor: fc.income,
                        side: BorderSide(
                            color: fc.income.withValues(alpha: 0.4)),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: const Text('Setor'),
                    ),
                  ),
                  const SizedBox(width: Gap.sm),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: account.balance > 0 ? onWithdraw : null,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        foregroundColor: fc.expense,
                        side: BorderSide(
                            color: fc.expense.withValues(alpha: 0.4)),
                      ),
                      icon: const Icon(Icons.remove_rounded, size: 17),
                      label: const Text('Tarik'),
                    ),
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

class SavingsAccountDetailScreen extends StatefulWidget {
  final int accountId;
  const SavingsAccountDetailScreen({super.key, required this.accountId});

  @override
  State<SavingsAccountDetailScreen> createState() =>
      _SavingsAccountDetailScreenState();
}

class _SavingsAccountDetailScreenState
    extends State<SavingsAccountDetailScreen> {
  List<SavingsEntryModel> _entries = const [];
  bool _loading = true;
  int _lastVersion = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ver = context.watch<AppState>().dataVersion;
    if (ver != _lastVersion) {
      _lastVersion = ver;
      _loadEntries();
    }
  }

  Future<void> _loadEntries() async {
    final list = await context
        .read<AppState>()
        .savingsRepo
        .entriesOf(widget.accountId);
    if (!mounted) return;
    setState(() {
      _entries = list;
      _loading = false;
    });
  }

  Future<void> _confirmDeleteAccount(SavingsAccountModel acc) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus rekening tabungan?'),
        content: Text(
          'Rekening "${acc.name}" beserta seluruh riwayat setor/tariknya akan dihapus permanen. Saldo utama Anda tidak terpengaruh.',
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
    if (ok == true && mounted) {
      await context.read<AppState>().deleteSavingsAccount(acc.id!);
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Rekening "${acc.name}" dihapus')),
        );
      }
    }
  }

  Future<void> _confirmDeleteEntry(SavingsEntryModel entry) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus mutasi tabungan?'),
        content: Text(
          '${entry.kind.label} sebesar ${Rupiah.format(entry.amount)} akan dihapus dan saldo tabungan dihitung ulang.',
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
    if (ok == true && mounted) {
      await context.read<AppState>().deleteSavingsEntry(entry.id!);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Mutasi tabungan dihapus')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final acc = app.savingsAccounts
        .where((a) => a.id == widget.accountId)
        .firstOrNull;

    if (acc == null) {
      return const Scaffold(body: SizedBox.shrink());
    }

    final fc = context.fc;
    final cs = Theme.of(context).colorScheme;
    final hasTarget = acc.targetAmount > 0;
    final reached = hasTarget && acc.balance >= acc.targetAmount;

    return Scaffold(
      appBar: AppBar(
        title: Text(acc.name),
        actions: [
          IconButton(
            tooltip: 'Ubah Rekening',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _openAccountEditor(context, existing: acc),
          ),
          IconButton(
            tooltip: 'Hapus Rekening',
            icon: Icon(Icons.delete_outline_rounded, color: fc.expense),
            onPressed: () => _confirmDeleteAccount(acc),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.page, Gap.sm, Gap.page, 96),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(Gap.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (acc.bankOrPlace.isNotEmpty) ...[
                    Text(
                      acc.bankOrPlace,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: fc.muted,
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      Rupiah.format(acc.balance),
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: cs.onSurface,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  if (hasTarget) ...[
                    const SizedBox(height: Gap.md),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: acc.targetRatio.clamp(0.0, 1.0),
                        minHeight: 7,
                        color: reached ? fc.income : cs.primary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Target ${Rupiah.format(acc.targetAmount)} (${acc.targetPercent}%)',
                            style: TextStyle(fontSize: 12.5, color: fc.muted),
                          ),
                        ),
                        Text(
                          reached
                              ? 'Target tercapai!'
                              : 'Kurang ${Rupiah.format(acc.targetRemaining)}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: reached ? fc.income : fc.muted,
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: Gap.lg),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => _openEntrySheet(
                              context, acc, SavingsEntryKind.deposit),
                          style: FilledButton.styleFrom(
                            backgroundColor: fc.income,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Setor'),
                        ),
                      ),
                      const SizedBox(width: Gap.md),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: acc.balance > 0
                              ? () => _openEntrySheet(
                                  context, acc, SavingsEntryKind.withdraw)
                              : null,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: fc.expense,
                            side: BorderSide(
                                color: fc.expense.withValues(alpha: 0.4)),
                          ),
                          icon: const Icon(Icons.remove_rounded, size: 18),
                          label: const Text('Tarik'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Gap.xl),
          Text(
            'Riwayat Mutasi (${_entries.length})',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: Gap.sm),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(Gap.xl),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (_entries.isEmpty)
            const EmptyState(
              icon: Icons.history_rounded,
              title: 'Belum ada mutasi',
              subtitle:
                  'Ketuk Setor untuk mulai menabung ke rekening ini.',
            )
          else
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (var i = 0; i < _entries.length; i++) ...[
                    if (i > 0) Divider(color: fc.line, indent: 68),
                    ListTile(
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: _entries[i].isDeposit
                              ? fc.incomeContainer
                              : fc.expenseContainer,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: Icon(
                          _entries[i].isDeposit
                              ? Icons.arrow_downward_rounded
                              : Icons.arrow_upward_rounded,
                          size: 19,
                          color: _entries[i].isDeposit
                              ? fc.income
                              : fc.expense,
                        ),
                      ),
                      title: Text(_entries[i].kind.label),
                      subtitle: Text(
                        [
                          if (_entries[i].note.isNotEmpty) _entries[i].note,
                          '${DateFmt.dateTime(_entries[i].wallTime)} WIB',
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            Rupiah.format(_entries[i].signedAmount,
                                withSign: true),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: _entries[i].isDeposit
                                  ? fc.income
                                  : fc.expense,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: Icon(Icons.delete_outline_rounded,
                                size: 18, color: fc.muted),
                            onPressed: () => _confirmDeleteEntry(_entries[i]),
                          ),
                        ],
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

Future<void> _openAccountEditor(
  BuildContext context, {
  SavingsAccountModel? existing,
}) async {
  final nameCtrl = TextEditingController(text: existing?.name ?? '');
  final placeCtrl = TextEditingController(text: existing?.bankOrPlace ?? '');
  final targetCtrl = TextEditingController(
    text: (existing != null && existing.targetAmount > 0)
        ? Rupiah.group(existing.targetAmount)
        : '',
  );
  final initialCtrl = TextEditingController();
  var selectedIcon = existing?.icon ?? 'savings';
  var saving = false;
  final formKey = GlobalKey<FormState>();

  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) {
        final cs = Theme.of(ctx).colorScheme;
        return Padding(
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
                        ? 'Rekening Tabungan Baru'
                        : 'Ubah Rekening Tabungan',
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
                  const SizedBox(height: Gap.lg),
                  TextFormField(
                    controller: nameCtrl,
                    autofocus: true,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 40,
                    decoration: const InputDecoration(
                      labelText: 'Nama Rekening',
                      hintText: 'Contoh: Dana Darurat, Tabungan BCA',
                      counterText: '',
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Nama rekening tidak boleh kosong'
                        : null,
                  ),
                  const SizedBox(height: Gap.md),
                  TextFormField(
                    controller: placeCtrl,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 40,
                    decoration: const InputDecoration(
                      labelText: 'Bank / Tempat Simpan (Opsional)',
                      hintText: 'Contoh: BCA, SeaBank, BRI, Celengan',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: Gap.md),
                  if (existing == null) ...[
                    TextFormField(
                      controller: initialCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        RupiahInputFormatter(),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Saldo Awal Tabungan (Opsional)',
                        prefixText: 'Rp ',
                        hintText: '0',
                      ),
                    ),
                    const SizedBox(height: Gap.md),
                  ],
                  TextFormField(
                    controller: targetCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      RupiahInputFormatter(),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Target Tabungan (Opsional)',
                      prefixText: 'Rp ',
                      hintText: '0',
                    ),
                  ),
                  const SizedBox(height: Gap.md),
                  Text(
                    'Pilih Ikon',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: ctx.fc.muted,
                    ),
                  ),
                  const SizedBox(height: Gap.sm),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final key in _savingsIcons)
                        Material(
                          color: selectedIcon == key
                              ? cs.primary
                              : cs.surfaceContainer,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                            onTap: () =>
                                setSheet(() => selectedIcon = key),
                            child: SizedBox(
                              width: 44,
                              height: 44,
                              child: Icon(
                                CategoryIcons.of(key),
                                size: 20,
                                color: selectedIcon == key
                                    ? cs.onPrimary
                                    : cs.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                    ],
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
                              final app = ctx.read<AppState>();
                              final target = Rupiah.parse(targetCtrl.text) ?? 0;
                              if (existing == null) {
                                final initBal =
                                    Rupiah.parse(initialCtrl.text) ?? 0;
                                await app.addSavingsAccount(
                                  name: nameCtrl.text.trim(),
                                  bankOrPlace: placeCtrl.text.trim(),
                                  targetAmount: target,
                                  icon: selectedIcon,
                                  initialDeposit: initBal,
                                );
                              } else {
                                await app.updateSavingsAccount(
                                  existing.copyWith(
                                    name: nameCtrl.text.trim(),
                                    bankOrPlace: placeCtrl.text.trim(),
                                    targetAmount: target,
                                    icon: selectedIcon,
                                  ),
                                );
                              }
                              if (ctx.mounted) Navigator.pop(ctx, true);
                            },
                      child: Text(
                          existing == null ? 'Simpan Rekening' : 'Simpan'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );

  nameCtrl.dispose();
  placeCtrl.dispose();
  targetCtrl.dispose();
  initialCtrl.dispose();

  if (saved == true && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(existing == null
            ? 'Rekening tabungan berhasil dibuat'
            : 'Rekening tabungan diperbarui'),
      ),
    );
  }
}

Future<void> _openEntrySheet(
  BuildContext context,
  SavingsAccountModel acc,
  SavingsEntryKind kind,
) async {
  final amountCtrl = TextEditingController();
  final noteCtrl = TextEditingController();
  final formKey = GlobalKey<FormState>();
  var saving = false;

  final isDeposit = kind == SavingsEntryKind.deposit;

  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) {
        final fc = ctx.fc;
        final accent = isDeposit ? fc.income : fc.expense;
        return Padding(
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
                  '${kind.label} Tabungan',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 2),
                Text(
                  '${acc.name} · Saldo ${Rupiah.format(acc.balance)}',
                  style: TextStyle(fontSize: 13, color: fc.muted),
                ),
                const SizedBox(height: Gap.lg),
                TextFormField(
                  controller: amountCtrl,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    RupiahInputFormatter(),
                  ],
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: accent,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Nominal',
                    prefixText: 'Rp ',
                    hintText: '0',
                  ),
                  validator: (v) {
                    final n = Rupiah.parse(v ?? '');
                    if (n == null || n <= 0) {
                      return 'Masukkan nominal lebih dari Rp0';
                    }
                    if (!isDeposit && n > acc.balance) {
                      return 'Nominal melebihi saldo tabungan (${Rupiah.format(acc.balance)})';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: Gap.md),
                TextFormField(
                  controller: noteCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  maxLength: 120,
                  decoration: const InputDecoration(
                    labelText: 'Catatan (Opsional)',
                    hintText: 'Contoh: Sisihkan bonus, keperluan mendadak...',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: Gap.xl),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: saving
                        ? null
                        : () async {
                            if (!(formKey.currentState?.validate() ?? false)) {
                              return;
                            }
                            setSheet(() => saving = true);
                            try {
                              await ctx.read<AppState>().addSavingsEntry(
                                    accountId: acc.id!,
                                    kind: kind,
                                    amount: Rupiah.parse(amountCtrl.text)!,
                                    occurredAt: WibTime.toEpoch(WibTime.now()),
                                    note: noteCtrl.text.trim(),
                                  );
                              if (ctx.mounted) Navigator.pop(ctx, true);
                            } catch (e) {
                              setSheet(() => saving = false);
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  SnackBar(
                                    content: Text(e
                                        .toString()
                                        .replaceFirst('Bad state: ', '')),
                                  ),
                                );
                              }
                            }
                          },
                    child: Text('Konfirmasi ${kind.label}'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );

  amountCtrl.dispose();
  noteCtrl.dispose();

  if (saved == true && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${kind.label} tabungan berhasil dicatat')),
    );
  }
}
