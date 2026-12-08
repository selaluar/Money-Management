import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/formatters.dart';
import '../core/utils/period.dart';
import '../core/utils/wib_time.dart';

class PeriodSelector extends StatelessWidget {
  final Period selected;
  final Future<void> Function(PeriodType type, {DateRange? custom}) onChanged;

  const PeriodSelector({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: Gap.page),
        itemCount: PeriodType.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: Gap.sm),
        itemBuilder: (context, index) {
          final type = PeriodType.values[index];
          final active = selected.type == type;
          final label = type == PeriodType.custom && active
              ? DateFmt.range(selected.range.start, selected.range.end)
              : type.label;
          return Material(
            color: active ? cs.primary : cs.surface,
            shape: StadiumBorder(
              side: BorderSide(
                color: active ? cs.primary : cs.outline,
              ),
            ),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: () async {
                if (type == PeriodType.custom) {
                  final picked = await _pickRange(context, selected.range);
                  if (picked != null) {
                    await onChanged(PeriodType.custom, custom: picked);
                  }
                } else {
                  await onChanged(type);
                }
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (type == PeriodType.custom) ...[
                      Icon(
                        Icons.date_range_rounded,
                        size: 15,
                        color: active ? cs.onPrimary : cs.onSurfaceVariant,
                      ),
                      const SizedBox(width: 5),
                    ],
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: active ? cs.onPrimary : cs.onSurface,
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
  }

  Future<DateRange?> _pickRange(BuildContext context, DateRange initial) async {
    final now = WibTime.today();
    final first = DateTime(2015, 1, 1);
    final last = DateTime(now.year + 1, 12, 31);
    final startLocal =
        DateTime(initial.start.year, initial.start.month, initial.start.day);
    final endLocal =
        DateTime(initial.end.year, initial.end.month, initial.end.day);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: first,
      lastDate: last,
      initialDateRange: DateTimeRange(
        start: startLocal.isBefore(first) ? first : startLocal,
        end: endLocal.isAfter(last) ? last : endLocal,
      ),
      locale: const Locale('id', 'ID'),
      helpText: 'Pilih Rentang Tanggal',
      saveText: 'Terapkan',
      cancelText: 'Batal',
    );
    if (picked == null) return null;
    return DateRange(
      WibTime.wall(picked.start.year, picked.start.month, picked.start.day),
      WibTime.wall(picked.end.year, picked.end.month, picked.end.day),
    );
  }
}
