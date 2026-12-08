import '../core/utils/period.dart';
import '../core/utils/wib_time.dart';
import '../data/models/transaction.dart';

/// Ringkasan pemasukan/pengeluaran.
class Summary {
  final int income;
  final int expense;
  final int count;

  const Summary({this.income = 0, this.expense = 0, this.count = 0});

  int get net => income - expense;
  bool get isEmpty => count == 0;

  static const zero = Summary();

  @override
  String toString() => 'Summary(in: $income, out: $expense, net: $net)';
}

class DaySummary {
  final DateTime date; // tanggal WIB
  final Summary summary;
  const DaySummary(this.date, this.summary);

  int get income => summary.income;
  int get expense => summary.expense;
  int get net => summary.net;
}

class MonthSummary {
  final int year;
  final int month;
  final Summary summary;
  const MonthSummary(this.year, this.month, this.summary);
  DateTime get date => WibTime.wall(year, month, 1);
}

class CategoryTotal {
  final int categoryId;
  final String name;
  final String icon;
  final int total;
  final int count;
  final double share; // 0..1
  const CategoryTotal({
    required this.categoryId,
    required this.name,
    required this.icon,
    required this.total,
    required this.count,
    required this.share,
  });
}

class GoalProgress {
  final int target;
  final int achieved;
  const GoalProgress(this.target, this.achieved);

  /// Persentase pencapaian (0..∞), dibulatkan ke bawah tidak dilakukan.
  double get ratio => target <= 0 ? 0 : achieved / target;
  int get percent => (ratio * 100).floor();
  int get remaining => (target - achieved) <= 0 ? 0 : target - achieved;
  bool get reached => target > 0 && achieved >= target;
}

/// Seluruh logika perhitungan keuangan. Murni (tanpa I/O) agar mudah diuji.
class FinanceCalculator {
  FinanceCalculator._();

  /// Saldo saat ini = Saldo awal + seluruh pemasukan - seluruh pengeluaran.
  static int balance(int initialBalance, int totalIncome, int totalExpense) =>
      initialBalance + totalIncome - totalExpense;

  static Summary summarize(Iterable<TransactionModel> txs) {
    var inc = 0, exp = 0, n = 0;
    for (final t in txs) {
      if (t.isIncome) {
        inc += t.amount;
      } else {
        exp += t.amount;
      }
      n++;
    }
    return Summary(income: inc, expense: exp, count: n);
  }

  /// Ringkasan untuk transaksi di dalam rentang tanggal tertentu saja.
  static Summary summarizeRange(
      Iterable<TransactionModel> txs, DateRange range) {
    final s = range.startEpoch, e = range.endEpochExclusive;
    return summarize(txs.where((t) => t.occurredAt >= s && t.occurredAt < e));
  }

  /// Rata-rata pendapatan bersih per hari = total bersih / jumlah hari.
  static double averageNetPerDay(Summary s, int dayCount) =>
      dayCount <= 0 ? 0 : s.net / dayCount;

  static double averagePerDay(int total, int dayCount) =>
      dayCount <= 0 ? 0 : total / dayCount;

  /// Kelompokkan per hari WIB (key = nomor hari).
  static Map<int, Summary> byDayNumber(Iterable<TransactionModel> txs) {
    final inc = <int, int>{}, exp = <int, int>{}, cnt = <int, int>{};
    for (final t in txs) {
      final d = t.dayNumber;
      cnt[d] = (cnt[d] ?? 0) + 1;
      if (t.isIncome) {
        inc[d] = (inc[d] ?? 0) + t.amount;
      } else {
        exp[d] = (exp[d] ?? 0) + t.amount;
      }
    }
    return {
      for (final d in cnt.keys)
        d: Summary(income: inc[d] ?? 0, expense: exp[d] ?? 0, count: cnt[d]!)
    };
  }

  /// Seri harian lengkap (hari tanpa transaksi bernilai nol).
  static List<DaySummary> dailySeries(
      Iterable<TransactionModel> txs, DateRange range) {
    final map = byDayNumber(txs);
    return [
      for (final d in range.days)
        DaySummary(d, map[WibTime.dayNumberOfDate(d)] ?? Summary.zero)
    ];
  }

  /// Seri bulanan dari [range.start] hingga [range.end].
  static List<MonthSummary> monthlySeries(
      Iterable<TransactionModel> txs, DateRange range) {
    final buckets = <int, List<TransactionModel>>{};
    for (final t in txs) {
      final w = t.wallTime;
      buckets.putIfAbsent(w.year * 12 + w.month - 1, () => []).add(t);
    }
    final out = <MonthSummary>[];
    var key = range.start.year * 12 + range.start.month - 1;
    final endKey = range.end.year * 12 + range.end.month - 1;
    while (key <= endKey) {
      out.add(MonthSummary(
          key ~/ 12, key % 12 + 1, summarize(buckets[key] ?? const [])));
      key++;
    }
    return out;
  }

  /// Total per kategori untuk satu jenis transaksi, urut terbesar.
  static List<CategoryTotal> categoryTotals(
      Iterable<TransactionModel> txs, TxType type) {
    final totals = <int, int>{}, counts = <int, int>{};
    final names = <int, String>{}, icons = <int, String>{};
    var grand = 0;
    for (final t in txs) {
      if (t.type != type) continue;
      totals[t.categoryId] = (totals[t.categoryId] ?? 0) + t.amount;
      counts[t.categoryId] = (counts[t.categoryId] ?? 0) + 1;
      names[t.categoryId] = t.categoryName ?? 'Tanpa kategori';
      icons[t.categoryId] = t.categoryIcon ?? 'other';
      grand += t.amount;
    }
    final list = [
      for (final id in totals.keys)
        CategoryTotal(
          categoryId: id,
          name: names[id]!,
          icon: icons[id]!,
          total: totals[id]!,
          count: counts[id]!,
          share: grand == 0 ? 0 : totals[id]! / grand,
        )
    ]..sort((a, b) => b.total.compareTo(a.total));
    return list;
  }

  /// Hari dengan total pemasukan tertinggi (null bila tidak ada pemasukan).
  static DaySummary? bestIncomeDay(Iterable<TransactionModel> txs) {
    DaySummary? best;
    byDayNumber(txs).forEach((day, s) {
      if (s.income <= 0) return;
      if (best == null ||
          s.income > best!.income ||
          (s.income == best!.income &&
              WibTime.dayNumberOfDate(best!.date) > day)) {
        best = DaySummary(WibTime.dateOfDayNumber(day), s);
      }
    });
    return best;
  }

  /// Jumlah hari yang memiliki pemasukan.
  static int incomeDaysCount(Iterable<TransactionModel> txs) =>
      byDayNumber(txs).values.where((s) => s.income > 0).length;

  /// Persentase perubahan; null bila pembanding nol.
  static double? percentChange(int current, int previous) {
    if (previous == 0) return null;
    return (current - previous) / previous.abs() * 100;
  }

  /// Total pengeluaran per kategori (untuk anggaran).
  static Map<int, int> expenseByCategory(Iterable<TransactionModel> txs) {
    final m = <int, int>{};
    for (final t in txs) {
      if (t.isIncome) continue;
      m[t.categoryId] = (m[t.categoryId] ?? 0) + t.amount;
    }
    return m;
  }
}
