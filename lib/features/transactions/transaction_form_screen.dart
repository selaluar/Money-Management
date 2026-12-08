import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/category_icons.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/wib_time.dart';
import '../../data/models/category.dart';
import '../../data/models/transaction.dart';
import '../../state/app_state.dart';
import '../categories/category_management_screen.dart';

class TransactionFormScreen extends StatefulWidget {
  final TransactionModel? existing;
  final TxType initialType;
  final DateTime? initialDate;

  const TransactionFormScreen({
    super.key,
    this.existing,
    this.initialType = TxType.expense,
    this.initialDate,
  });

  @override
  State<TransactionFormScreen> createState() => _TransactionFormScreenState();
}

class _TransactionFormScreenState extends State<TransactionFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _amountFocus = FocusNode();

  late TxType _type;
  int? _categoryId;
  late DateTime _wallDateTime;
  late String _method;
  bool _saving = false;
  String? _categoryError;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    if (ex != null) {
      _type = ex.type;
      _categoryId = ex.categoryId;
      _wallDateTime = ex.wallTime;
      _method = ex.method.isEmpty ? PaymentMethods.cash : ex.method;
      _amountCtrl.text = Rupiah.group(ex.amount);
      _noteCtrl.text = ex.note;
    } else {
      _type = widget.initialType;
      final now = WibTime.now();
      if (widget.initialDate != null) {
        _wallDateTime = WibTime.wall(
          widget.initialDate!.year,
          widget.initialDate!.month,
          widget.initialDate!.day,
          now.hour,
          now.minute,
        );
      } else {
        _wallDateTime = now;
      }
      _method = PaymentMethods.cash;
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    _amountFocus.dispose();
    super.dispose();
  }

  void _ensureValidCategory(List<CategoryModel> cats) {
    if (cats.isEmpty) return;
    if (_categoryId == null || !cats.any((c) => c.id == _categoryId)) {
      _categoryId = cats.first.id;
    }
  }

  void _switchType(TxType next) {
    if (_type == next) return;
    setState(() {
      _type = next;
      _categoryId = null;
      _categoryError = null;
    });
  }

  void _addQuickAmount(int delta) {
    final current = Rupiah.parse(_amountCtrl.text) ?? 0;
    final next = current + delta;
    final formatted = Rupiah.group(next);
    _amountCtrl.value = TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }

  Future<void> _pickDate() async {
    final now = WibTime.today();
    final picked = await showDatePicker(
      context: context,
      initialDate:
          DateTime(_wallDateTime.year, _wallDateTime.month, _wallDateTime.day),
      firstDate: DateTime(2015, 1, 1),
      lastDate: DateTime(now.year + 1, 12, 31),
      locale: const Locale('id', 'ID'),
      helpText: 'Pilih Tanggal Transaksi',
      confirmText: 'Pilih',
      cancelText: 'Batal',
    );
    if (picked == null) return;
    setState(() {
      _wallDateTime = WibTime.wall(
        picked.year,
        picked.month,
        picked.day,
        _wallDateTime.hour,
        _wallDateTime.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: _wallDateTime.hour,
        minute: _wallDateTime.minute,
      ),
      helpText: 'Pilih Waktu (WIB)',
      confirmText: 'Pilih',
      cancelText: 'Batal',
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null) return;
    setState(() {
      _wallDateTime = WibTime.wall(
        _wallDateTime.year,
        _wallDateTime.month,
        _wallDateTime.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  Future<void> _submit() async {
    if (_saving) return;
    final validForm = _formKey.currentState?.validate() ?? false;
    if (_categoryId == null) {
      setState(() => _categoryError = 'Pilih kategori terlebih dahulu');
      return;
    }
    if (!validForm) return;

    final amount = Rupiah.parse(_amountCtrl.text);
    if (amount == null || amount <= 0) return;

    setState(() => _saving = true);
    try {
      final app = context.read<AppState>();
      final epoch = WibTime.toEpoch(_wallDateTime);
      if (_isEdit) {
        final updated = widget.existing!.copyWith(
          type: _type,
          amount: amount,
          categoryId: _categoryId!,
          occurredAt: epoch,
          method: _method,
          note: _noteCtrl.text.trim(),
        );
        await app.updateTransaction(updated);
      } else {
        await app.addTransaction(
          type: _type,
          amount: amount,
          categoryId: _categoryId!,
          occurredAt: epoch,
          method: _method,
          note: _noteCtrl.text.trim(),
        );
      }
      if (!mounted) return;
      HapticFeedback.lightImpact();
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEdit
                ? 'Transaksi berhasil diperbarui'
                : '${_type.label} ${Rupiah.format(amount)} dicatat',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan transaksi: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final categories = app.categoriesOf(_type);
    _ensureValidCategory(categories);

    final fc = context.fc;
    final cs = Theme.of(context).colorScheme;
    final accent = _type == TxType.income ? fc.income : fc.expense;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit Transaksi' : 'Catat Transaksi'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(Gap.page, Gap.sm, Gap.page, 100),
          children: [
            // Switcher Pemasukan / Pengeluaran
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: cs.surfaceContainer,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _TypeTab(
                      label: 'Pengeluaran',
                      icon: Icons.arrow_upward_rounded,
                      selected: _type == TxType.expense,
                      color: fc.expense,
                      onTap: () => _switchType(TxType.expense),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _TypeTab(
                      label: 'Pemasukan',
                      icon: Icons.arrow_downward_rounded,
                      selected: _type == TxType.income,
                      color: fc.income,
                      onTap: () => _switchType(TxType.income),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Gap.xl),

            // Input Nominal
            Text(
              _type == TxType.income
                  ? 'Nominal Pemasukan'
                  : 'Nominal Pengeluaran',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: fc.muted,
              ),
            ),
            const SizedBox(height: Gap.sm),
            TextFormField(
              controller: _amountCtrl,
              focusNode: _amountFocus,
              autofocus: !_isEdit,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                RupiahInputFormatter(),
              ],
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: accent,
                letterSpacing: -0.5,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              decoration: InputDecoration(
                prefixText: 'Rp ',
                prefixStyle: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: fc.muted,
                ),
                hintText: '0',
                hintStyle: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: fc.muted.withValues(alpha: 0.45),
                ),
              ),
              validator: (v) {
                final parsed = Rupiah.parse(v ?? '');
                if (parsed == null || parsed <= 0) {
                  return 'Masukkan nominal yang valid (lebih dari Rp0)';
                }
                return null;
              },
            ),
            const SizedBox(height: Gap.sm),

            // Tombol cepat nominal
            Wrap(
              spacing: Gap.sm,
              runSpacing: Gap.sm,
              children: [
                for (final v in const [10000, 20000, 50000, 100000])
                  ActionChip(
                    label: Text('+${Rupiah.compact(v)}'),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _addQuickAmount(v),
                  ),
                if (_amountCtrl.text.isNotEmpty)
                  ActionChip(
                    label: const Text('Hapus'),
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      _amountCtrl.clear();
                      setState(() {});
                    },
                  ),
              ],
            ),
            const SizedBox(height: Gap.xl),

            // Kategori / Sumber
            Row(
              children: [
                Expanded(
                  child: Text(
                    _type == TxType.income ? 'Sumber Pemasukan' : 'Kategori',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: fc.muted,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            CategoryManagementScreen(initialType: _type),
                      ),
                    );
                  },
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                  icon: const Icon(Icons.tune_rounded, size: 16),
                  label: const Text('Kelola'),
                ),
              ],
            ),
            if (_categoryError != null)
              Padding(
                padding: const EdgeInsets.only(bottom: Gap.sm),
                child: Text(
                  _categoryError!,
                  style: TextStyle(color: cs.error, fontSize: 12.5),
                ),
              ),
            const SizedBox(height: Gap.xs),
            Wrap(
              spacing: Gap.sm,
              runSpacing: Gap.sm,
              children: [
                for (final cat in categories)
                  _CategoryChip(
                    category: cat,
                    selected: _categoryId == cat.id,
                    accent: accent,
                    onTap: () => setState(() {
                      _categoryId = cat.id;
                      _categoryError = null;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: Gap.xl),

            // Tanggal & Waktu WIB
            Text(
              'Tanggal & Waktu (WIB)',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: fc.muted,
              ),
            ),
            const SizedBox(height: Gap.sm),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.calendar_today_outlined, size: 18),
                    label: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        DateFmt.dayMonthYear(_wallDateTime),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: Gap.sm),
                Expanded(
                  flex: 2,
                  child: OutlinedButton.icon(
                    onPressed: _pickTime,
                    icon: const Icon(Icons.schedule_rounded, size: 18),
                    label: Text('${DateFmt.time(_wallDateTime)} WIB'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Gap.xl),

            // Metode penerimaan / pembayaran
            Text(
              _type == TxType.income
                  ? 'Metode Penerimaan'
                  : 'Metode Pembayaran',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: fc.muted,
              ),
            ),
            const SizedBox(height: Gap.sm),
            Wrap(
              spacing: Gap.sm,
              runSpacing: Gap.sm,
              children: [
                for (final m in PaymentMethods.all)
                  ChoiceChip(
                    label: Text(m),
                    selected: _method == m,
                    showCheckmark: false,
                    labelStyle: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _method == m ? cs.onPrimary : cs.onSurface,
                    ),
                    onSelected: (_) => setState(() => _method = m),
                  ),
              ],
            ),
            const SizedBox(height: Gap.xl),

            // Catatan tambahan
            Text(
              'Catatan (Opsional)',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: fc.muted,
              ),
            ),
            const SizedBox(height: Gap.sm),
            TextFormField(
              controller: _noteCtrl,
              maxLines: 2,
              maxLength: 160,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Contoh: Makan siang, isi pertalite, bonus orderan...',
                counterText: '',
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.page, Gap.sm, Gap.page, Gap.md),
          child: FilledButton(
            onPressed: _saving ? null : _submit,
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: Colors.white,
            ),
            child: _saving
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    _isEdit
                        ? 'Simpan Perubahan'
                        : 'Simpan ${_type.label}',
                  ),
          ),
        ),
      ),
    );
  }
}

class _TypeTab extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  const _TypeTab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: selected ? color : Colors.transparent,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 17,
                color: selected ? Colors.white : cs.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final CategoryModel category;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _CategoryChip({
    required this.category,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: selected ? accent : cs.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: selected ? accent : cs.outline),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                CategoryIcons.of(category.icon),
                size: 17,
                color: selected ? Colors.white : cs.onSurfaceVariant,
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  category.name,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : cs.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
