import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/category_icons.dart';
import '../core/utils/formatters.dart';
import '../data/models/transaction.dart';
import '../features/transactions/transaction_form_screen.dart';
import '../state/app_state.dart';

Future<void> showTransactionDetailSheet(
    BuildContext context, TransactionModel tx) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetCtx) {
      final fc = sheetCtx.fc;
      final cs = Theme.of(sheetCtx).colorScheme;
      final accent = tx.isIncome ? fc.income : fc.expense;
      final tint = tx.isIncome ? fc.incomeContainer : fc.expenseContainer;

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: tint,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Icon(
                      CategoryIcons.of(tx.categoryIcon),
                      color: accent,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: Gap.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tx.categoryName ?? 'Lainnya',
                          style: Theme.of(sheetCtx).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: tint,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            tx.type.label,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: accent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Gap.xl),
              Text(
                Rupiah.format(tx.signedAmount, withSign: true),
                style: Theme.of(sheetCtx).textTheme.headlineMedium?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
              ),
              const SizedBox(height: Gap.lg),
              Divider(color: fc.line),
              const SizedBox(height: Gap.md),
              _DetailRow(
                icon: Icons.calendar_today_outlined,
                label: 'Tanggal & Waktu',
                value:
                    '${DateFmt.full(tx.wallTime)}, ${DateFmt.time(tx.wallTime)} WIB',
              ),
              const SizedBox(height: Gap.md),
              _DetailRow(
                icon: MethodIcons.of(tx.method),
                label: tx.isIncome ? 'Metode Penerimaan' : 'Metode Pembayaran',
                value: tx.method.isEmpty ? '-' : tx.method,
              ),
              const SizedBox(height: Gap.md),
              _DetailRow(
                icon: Icons.notes_rounded,
                label: 'Catatan',
                value: tx.note.isEmpty ? 'Tidak ada catatan' : tx.note,
                muted: tx.note.isEmpty,
              ),
              const SizedBox(height: Gap.xxl),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final confirmed = await showDialog<bool>(
                          context: sheetCtx,
                          builder: (dCtx) => AlertDialog(
                            title: const Text('Hapus transaksi?'),
                            content: Text(
                              'Transaksi ${tx.categoryName ?? ''} sebesar ${Rupiah.format(tx.amount)} akan dihapus dan saldo diperbarui otomatis.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(dCtx, false),
                                child: const Text('Batal'),
                              ),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: fc.expense,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () => Navigator.pop(dCtx, true),
                                child: const Text('Hapus'),
                              ),
                            ],
                          ),
                        );
                        if (confirmed == true && sheetCtx.mounted) {
                          final app = sheetCtx.read<AppState>();
                          await app.deleteTransaction(tx.id!);
                          if (sheetCtx.mounted) {
                            Navigator.pop(sheetCtx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Transaksi berhasil dihapus'),
                              ),
                            );
                          }
                        }
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: fc.expense,
                        side: BorderSide(color: fc.expense.withValues(alpha: 0.4)),
                      ),
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: const Text('Hapus'),
                    ),
                  ),
                  const SizedBox(width: Gap.md),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetCtx);
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                TransactionFormScreen(existing: tx),
                          ),
                        );
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: cs.primary,
                        foregroundColor: cs.onPrimary,
                      ),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Edit'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool muted;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.muted = false,
  });

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    final cs = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: fc.muted),
        const SizedBox(width: Gap.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(fontSize: 12, color: fc.muted)),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: muted ? FontWeight.w400 : FontWeight.w600,
                  color: muted ? fc.muted : cs.onSurface,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
