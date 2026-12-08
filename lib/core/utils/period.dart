import 'wib_time.dart';

enum PeriodType { today, yesterday, thisWeek, thisMonth, thisYear, custom }

extension PeriodTypeLabel on PeriodType {
  String get label => switch (this) {
        PeriodType.today => 'Hari ini',
        PeriodType.yesterday => 'Kemarin',
        PeriodType.thisWeek => 'Minggu ini',
        PeriodType.thisMonth => 'Bulan ini',
        PeriodType.thisYear => 'Tahun ini',
        PeriodType.custom => 'Khusus',
      };
}

/// Rentang tanggal inklusif dalam kalender WIB: [start] .. [end] (tanggal saja).
class DateRange {
  final DateTime start;
  final DateTime end;

  DateRange(DateTime start, DateTime end)
      : start = WibTime.dateOnly(start),
        end = WibTime.dateOnly(end) {
    assert(!this.end.isBefore(this.start), 'end sebelum start');
  }

  /// Epoch ms awal (inklusif).
  int get startEpoch => WibTime.toEpoch(start);

  /// Epoch ms akhir (eksklusif) = awal hari setelah [end].
  int get endEpochExclusive => WibTime.toEpoch(WibTime.addDays(end, 1));

  /// Jumlah hari dalam rentang (inklusif).
  int get dayCount =>
      WibTime.dayNumberOfDate(end) - WibTime.dayNumberOfDate(start) + 1;

  bool contains(DateTime wall) {
    final d = WibTime.dateOnly(wall);
    return !d.isBefore(start) && !d.isAfter(end);
  }

  /// Rentang sebelumnya dengan panjang hari yang sama.
  DateRange previous() {
    final len = dayCount;
    return DateRange(WibTime.addDays(start, -len), WibTime.addDays(start, -1));
  }

  Iterable<DateTime> get days sync* {
    for (var i = 0; i < dayCount; i++) {
      yield WibTime.addDays(start, i);
    }
  }

  @override
  bool operator ==(Object other) =>
      other is DateRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'DateRange($start - $end)';
}

class Period {
  final PeriodType type;
  final DateRange range;

  const Period(this.type, this.range);

  static Period of(PeriodType type, {DateRange? custom, DateTime? now}) {
    final t = WibTime.dateOnly(now ?? WibTime.now());
    switch (type) {
      case PeriodType.today:
        return Period(type, DateRange(t, t));
      case PeriodType.yesterday:
        final y = WibTime.addDays(t, -1);
        return Period(type, DateRange(y, y));
      case PeriodType.thisWeek:
        // Minggu dimulai hari Senin.
        final start = WibTime.addDays(t, -(t.weekday - 1));
        return Period(type, DateRange(start, t));
      case PeriodType.thisMonth:
        return Period(type, DateRange(WibTime.wall(t.year, t.month, 1), t));
      case PeriodType.thisYear:
        return Period(type, DateRange(WibTime.wall(t.year, 1, 1), t));
      case PeriodType.custom:
        return Period(type, custom ?? DateRange(t, t));
    }
  }

  /// Periode pembanding sebelumnya yang setara.
  DateRange previousRange() {
    final s = range.start;
    switch (type) {
      case PeriodType.thisMonth:
        // Bandingkan dengan tanggal yang sama di bulan lalu.
        final prevStart = WibTime.wall(s.year, s.month - 1, 1);
        final maxDay = WibTime.daysInMonth(prevStart.year, prevStart.month);
        final endDay = range.end.day > maxDay ? maxDay : range.end.day;
        return DateRange(
            prevStart, WibTime.wall(prevStart.year, prevStart.month, endDay));
      case PeriodType.thisYear:
        final prevStart = WibTime.wall(s.year - 1, 1, 1);
        final e = range.end;
        final maxDay = WibTime.daysInMonth(s.year - 1, e.month);
        return DateRange(prevStart,
            WibTime.wall(s.year - 1, e.month, e.day > maxDay ? maxDay : e.day));
      default:
        return range.previous();
    }
  }
}
