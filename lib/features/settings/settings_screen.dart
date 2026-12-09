import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/period.dart';
import '../../data/repositories/repositories.dart';
import '../../services/export_service.dart';
import '../../state/app_state.dart';
import '../calendar/calendar_screen.dart';
import '../categories/category_management_screen.dart';
import '../goals/goals_screen.dart';
import '../recurring/recurring_expenses_screen.dart';
import '../savings/savings_screen.dart';
import '../security/pin_lock_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _busy = false;
  bool _biometricSupported = false;

  @override
  void initState() {
    super.initState();
    _checkBiometric();
  }

  Future<void> _checkBiometric() async {
    final available =
        await context.read<AppState>().securityService.isBiometricAvailable();
    if (mounted) setState(() => _biometricSupported = available);
  }

  Future<void> _editInitialBalance() async {
    final app = context.read<AppState>();
    final ctrl = TextEditingController(
      text: app.settings.initialBalance > 0
          ? Rupiah.group(app.settings.initialBalance)
          : '',
    );
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Saldo Awal'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Saldo awal digunakan sebagai titik mulai perhitungan saldo saat ini dan tidak dihitung sebagai pemasukan harian maupun bulanan.',
              style: TextStyle(fontSize: 12.5, color: ctx.fc.muted, height: 1.4),
            ),
            const SizedBox(height: Gap.md),
            TextField(
              controller: ctrl,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                RupiahInputFormatter(),
              ],
              decoration: const InputDecoration(
                prefixText: 'Rp ',
                hintText: '0',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () async {
              final value = Rupiah.parse(ctrl.text) ?? 0;
              await app.setInitialBalance(value);
              if (ctx.mounted) Navigator.pop(ctx, true);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Saldo awal berhasil diperbarui')),
      );
    }
  }

  Future<void> _pickTheme() async {
    final app = context.read<AppState>();
    final chosen = await showModalBottomSheet<ThemeMode>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: Gap.page, vertical: Gap.sm),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Pilih Tema',
                    style: Theme.of(ctx).textTheme.titleLarge),
              ),
            ),
            for (final item in const [
              (ThemeMode.system, 'Ikuti Sistem', Icons.brightness_auto_outlined),
              (ThemeMode.light, 'Mode Terang', Icons.light_mode_outlined),
              (ThemeMode.dark, 'Mode Gelap', Icons.dark_mode_outlined),
            ])
              ListTile(
                leading: Icon(item.$3),
                title: Text(item.$2),
                trailing: app.settings.themeMode == item.$1
                    ? Icon(Icons.check_rounded,
                        color: Theme.of(ctx).colorScheme.primary)
                    : null,
                onTap: () => Navigator.pop(ctx, item.$1),
              ),
            const SizedBox(height: Gap.md),
          ],
        ),
      ),
    );
    if (chosen != null) {
      await app.setThemeMode(chosen);
    }
  }

  Future<void> _togglePin(bool enable) async {
    final app = context.read<AppState>();
    if (enable) {
      final ok = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => const PinLockScreen(mode: PinMode.setup)),
      );
      if (ok == true && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Kunci PIN berhasil diaktifkan')),
        );
      }
    } else {
      final ok = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => const PinLockScreen(
            mode: PinMode.verify,
            title: 'Verifikasi untuk Menonaktifkan PIN',
          ),
        ),
      );
      if (ok == true && mounted) {
        await app.disablePin();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Kunci PIN dinonaktifkan')),
          );
        }
      }
    }
  }

  Future<void> _changePin() async {
    final verified = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => const PinLockScreen(
          mode: PinMode.verify,
          title: 'Masukkan PIN Lama',
        ),
      ),
    );
    if (verified != true || !mounted) return;
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const PinLockScreen(mode: PinMode.setup)),
    );
    if (ok == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PIN berhasil diubah')),
      );
    }
  }

  Future<void> _backupData() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final app = context.read<AppState>();
      final file = await app.backupService.writeBackupFile();
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          subject: 'Backup Data MoneyDaily',
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup gagal: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreData() async {
    if (_busy) return;
    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (picked.isEmpty) return;
      final path = picked.first.path;
      if (path == null) return;

      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Pulihkan data backup?'),
          content: const Text(
            'Seluruh transaksi, kategori, dan anggaran saat ini akan diganti dengan data dari file backup terpilih.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Pulihkan'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;

      setState(() => _busy = true);
      final content = await File(path).readAsString();
      if (!mounted) return;
      final res = await context.read<AppState>().restoreFromJson(content);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Berhasil memulihkan ${res.transactions} transaksi dan ${res.categories} kategori',
            ),
          ),
        );
      }
    } on FormatException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memulihkan backup: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportFile(String format) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final app = context.read<AppState>();
      final txs = await app.txRepo.query(const TxQuery());
      final range = Period.of(PeriodType.thisMonth).range;
      final file = format == 'csv'
          ? await ExportService.writeCsvFile(txs, label: 'Semua')
          : await ExportService.writePdfReport(
              transactions: await app.txRepo.query(TxQuery(
                startEpoch: range.startEpoch,
                endEpoch: range.endEpochExclusive,
              )),
              range: range,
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
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ekspor gagal: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmResetAll() async {
    // Konfirmasi lapis 1
    final step1 = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus seluruh data?'),
        content: const Text(
          'Semua transaksi, anggaran, kategori kustom, saldo awal, dan PIN akan dihapus permanen. Pastikan Anda sudah membuat backup terlebih dahulu.',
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
            child: const Text('Lanjutkan'),
          ),
        ],
      ),
    );
    if (step1 != true || !mounted) return;

    // Konfirmasi lapis 2: ketik HAPUS
    final ctrl = TextEditingController();
    var valid = false;
    final step2 = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Konfirmasi Akhir'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Ketik kata HAPUS untuk menghapus semua data secara permanen:'),
              const SizedBox(height: Gap.md),
              TextField(
                controller: ctrl,
                autofocus: true,
                textCapitalization: TextCapitalization.characters,
                onChanged: (v) =>
                    setDlg(() => valid = v.trim().toUpperCase() == 'HAPUS'),
                decoration: const InputDecoration(hintText: 'HAPUS'),
              ),
            ],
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
              onPressed: valid ? () => Navigator.pop(ctx, true) : null,
              child: const Text('Hapus Permanen'),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();

    if (step2 == true && mounted) {
      await context.read<AppState>().resetAllData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Seluruh data telah dihapus')),
        );
      }
    }
  }

  String _themeLabel(ThemeMode m) => switch (m) {
        ThemeMode.light => 'Mode Terang',
        ThemeMode.dark => 'Mode Gelap',
        ThemeMode.system => 'Ikuti Sistem',
      };

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.settings;
    final fc = context.fc;

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.page, Gap.sm, Gap.page, 96),
        children: [
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(bottom: Gap.md),
              child: LinearProgressIndicator(),
            ),

          _SectionLabel('Keuangan'),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.account_balance_wallet_outlined),
                  title: const Text('Saldo Awal'),
                  subtitle: Text(Rupiah.format(s.initialBalance)),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _editInitialBalance,
                ),
                Divider(color: fc.line, indent: 56),
                ListTile(
                  leading: const Icon(Icons.savings_outlined),
                  title: const Text('Rekening Tabungan'),
                  subtitle: Text(
                    '${app.savingsAccounts.length} rekening · ${Rupiah.format(app.totalSavingsBalance)}',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SavingsScreen()),
                  ),
                ),
                Divider(color: fc.line, indent: 56),
                ListTile(
                  leading: const Icon(Icons.event_repeat_rounded),
                  title: const Text('Pengeluaran Rutin Bulanan'),
                  subtitle: Text(
                    app.recurringExpenses.isEmpty
                        ? 'Tagihan tetap bulanan'
                        : '${Rupiah.format(app.totalMonthlyRecurring)}/bulan · ${app.unpaidRecurringCount} belum dibayar',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const RecurringExpensesScreen()),
                  ),
                ),
                Divider(color: fc.line, indent: 56),
                ListTile(
                  leading: const Icon(Icons.category_outlined),
                  title: const Text('Kelola Kategori'),
                  subtitle: Text('${app.categories.length} kategori tersimpan'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const CategoryManagementScreen()),
                  ),
                ),
                Divider(color: fc.line, indent: 56),
                ListTile(
                  leading: const Icon(Icons.flag_outlined),
                  title: const Text('Target Keuangan & Anggaran'),
                  subtitle: Text(
                    s.goalsEnabled || s.budgetsEnabled ? 'Aktif' : 'Nonaktif',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const GoalsScreen()),
                  ),
                ),
                Divider(color: fc.line, indent: 56),
                ListTile(
                  leading: const Icon(Icons.calendar_month_outlined),
                  title: const Text('Kalender Keuangan'),
                  subtitle: const Text('Ringkasan pemasukan & pengeluaran harian'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const CalendarScreen()),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Gap.xl),

          _SectionLabel('Tampilan'),
          Card(
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: const Icon(Icons.palette_outlined),
              title: const Text('Tema Aplikasi'),
              subtitle: Text(_themeLabel(s.themeMode)),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: _pickTheme,
            ),
          ),
          const SizedBox(height: Gap.xl),

          _SectionLabel('Keamanan'),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.pin_outlined),
                  title: const Text('Kunci PIN'),
                  subtitle: const Text('Lindungi aplikasi dengan 6 digit PIN'),
                  value: s.pinEnabled,
                  onChanged: _togglePin,
                ),
                if (s.pinEnabled) ...[
                  Divider(color: fc.line, indent: 56),
                  ListTile(
                    leading: const Icon(Icons.password_rounded),
                    title: const Text('Ubah PIN'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: _changePin,
                  ),
                  Divider(color: fc.line, indent: 56),
                  SwitchListTile(
                    secondary: const Icon(Icons.fingerprint_rounded),
                    title: const Text('Autentikasi Biometrik'),
                    subtitle: Text(
                      _biometricSupported
                          ? 'Buka kunci dengan sidik jari atau wajah'
                          : 'Biometrik tidak tersedia di perangkat ini',
                    ),
                    value: s.biometricEnabled,
                    onChanged: _biometricSupported
                        ? (v) => app.setBiometricEnabled(v)
                        : null,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: Gap.xl),

          _SectionLabel('Data, Backup & Ekspor'),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.cloud_upload_outlined),
                  title: const Text('Backup Data (JSON)'),
                  subtitle: const Text('Simpan salinan cadangan seluruh data lokal'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _backupData,
                ),
                Divider(color: fc.line, indent: 56),
                ListTile(
                  leading: const Icon(Icons.restore_rounded),
                  title: const Text('Pulihkan Data (Restore)'),
                  subtitle: const Text('Impor dari file backup JSON MoneyDaily'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _restoreData,
                ),
                Divider(color: fc.line, indent: 56),
                ListTile(
                  leading: const Icon(Icons.table_chart_outlined),
                  title: const Text('Ekspor Transaksi ke CSV'),
                  subtitle: Text('${app.totalTxCount} transaksi tersimpan'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _exportFile('csv'),
                ),
                Divider(color: fc.line, indent: 56),
                ListTile(
                  leading: const Icon(Icons.picture_as_pdf_outlined),
                  title: const Text('Ekspor Laporan Bulan Ini (PDF)'),
                  subtitle: const Text('Laporan ringkasan & daftar transaksi'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _exportFile('pdf'),
                ),
              ],
            ),
          ),
          const SizedBox(height: Gap.xl),

          _SectionLabel('Zona Bahaya'),
          Card(
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: Icon(Icons.delete_forever_outlined, color: fc.expense),
              title: Text(
                'Hapus Seluruh Data',
                style: TextStyle(color: fc.expense),
              ),
              subtitle: const Text('Reset aplikasi ke kondisi awal'),
              onTap: _confirmResetAll,
            ),
          ),
          const SizedBox(height: Gap.xl),
          Center(
            child: Text(
              'MoneyDaily v1.1.0 · 100% Offline · Zona Waktu WIB',
              style: TextStyle(fontSize: 12, color: fc.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: Gap.sm),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
          color: context.fc.muted,
        ),
      ),
    );
  }
}
