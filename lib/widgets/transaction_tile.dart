import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/category_icons.dart';
import '../core/utils/formatters.dart';
import '../data/models/transaction.dart';

class TransactionTile extends StatelessWidget {
  final TransactionModel tx;
  final VoidCallback? onTap;
  final bool showDate;

  const TransactionTile({
    super.key,
    required this.tx,
    this.onTap,
    this.showDate = false,
  });

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    final cs = Theme.of(context).colorScheme;
    final accent = tx.isIncome ? fc.income : fc.expense;
    final tint = tx.isIncome ? fc.incomeContainer : fc.expenseContainer;

    final subtitleParts = <String>[
      if (tx.note.isNotEmpty) tx.note,
      if (tx.method.isNotEmpty) tx.method,
      showDate
          ? DateFmt.dateTime(tx.wallTime)
          : '${DateFmt.time(tx.wallTime)} WIB',
    ];

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Gap.page,
          vertical: Gap.md,
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: tint,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Icon(
                CategoryIcons.of(tx.categoryIcon),
                color: accent,
                size: 20,
              ),
            ),
            const SizedBox(width: Gap.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tx.categoryName ?? 'Lainnya',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontSize: 14.5,
                          color: cs.onSurface,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitleParts.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: fc.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: Gap.sm),
            Text(
              Rupiah.format(tx.signedAmount, withSign: true),
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: accent,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
