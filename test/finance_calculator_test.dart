import 'package:flutter_test/flutter_test.dart';
import 'package:moneydaily/core/utils/formatters.dart';
import 'package:moneydaily/core/utils/period.dart';
import 'package:moneydaily/core/utils/wib_time.dart';
import 'package:moneydaily/data/models/transaction.dart';
import 'package:moneydaily/services/finance_calculator.dart';
import 'package:moneydaily/services/security_service.dart';

TransactionModel _tx({
  int id = 1,
  required TxType type,
  required int amount,
  int categoryId = 1,
  String categoryName = 'Kategori',
  required DateTime wall,
}) {
  final ms = WibTime.toEpoch(wall);
  return TransactionModel(
    id: id,
    type: type,
    amount: amount,
    categoryId: categoryId,
    categoryName: categoryName,
    occurredAt: ms,
    method: 'Tunai',
    createdAt: ms,
    updatedAt: ms,
  );
}

void main() {
  group('FinanceCalculator', () {
    test('menghitung contoh harian dari spesifikasi dengan akurat', () {
      final today = WibTime.wall(2026, 12, 8, 10, 0);
      final txs = [
        _tx(id: 1, type: TxType.income, amount: 150000, wall: today),
        _tx(id: 2, type: TxType.income, amount: 20000, wall: today),
        _tx(id: 3, type: TxType.expense, amount: 25000, wall: today),
        _tx(id: 4, type: TxType.expense, amount: 15000, wall: today),
        _tx(id: 5, type: TxType.expense, amount: 10000, wall: today),
      ];

      final sum = FinanceCalculator.summarize(txs);
      expect(sum.income, 170000);
      expect(sum.expense, 50000);
      expect(sum.net, 120000);

      // Saldo awal 500.000 -> saldo saat ini 620.000, tidak masuk pemasukan harian.
      expect(FinanceCalculator.balance(500000, sum.income, sum.expense), 620000);
    });

    test('rata-rata pendapatan bersih harian & seri harian', () {
      final range = DateRange(
        WibTime.wall(2026, 12, 1),
        WibTime.wall(2026, 12, 4),
      );
      expect(range.dayCount, 4);

      final txs = [
        _tx(
            id: 1,
            type: TxType.income,
            amount: 200000,
            wall: WibTime.wall(2026, 12, 1, 9, 0)),
        _tx(
            id: 2,
            type: TxType.expense,
            amount: 40000,
            wall: WibTime.wall(2026, 12, 1, 14, 0)),
        _tx(
            id: 3,
            type: TxType.income,
            amount: 100000,
            wall: WibTime.wall(2026, 12, 3, 23, 30)),
        _tx(
            id: 4,
            type: TxType.expense,
            amount: 60000,
            wall: WibTime.wall(2026, 12, 4, 0, 15)),
      ];

      final sum = FinanceCalculator.summarizeRange(txs, range);
      expect(sum.net, 200000);
      expect(FinanceCalculator.averageNetPerDay(sum, range.dayCount), 50000);
      expect(FinanceCalculator.incomeDaysCount(txs), 2);

      final best = FinanceCalculator.bestIncomeDay(txs)!;
      expect(best.date, WibTime.wall(2026, 12, 1));
      expect(best.income, 200000);

      final series = FinanceCalculator.dailySeries(txs, range);
      expect(series.length, 4);
      expect(series[0].net, 160000);
      expect(series[1].net, 0);
      expect(series[2].net, 100000);
      expect(series[3].net, -60000);
    });

    test('batas hari WIB bekerja akurat pada pukul 23:59 dan 00:01 WIB', () {
      final beforeMidnight = WibTime.toEpoch(WibTime.wall(2026, 12, 8, 23, 59));
      final afterMidnight = WibTime.toEpoch(WibTime.wall(2026, 12, 9, 0, 1));
      expect(WibTime.dayNumber(afterMidnight) - WibTime.dayNumber(beforeMidnight), 1);
    });

    test('categoryTotals mengurutkan dari terbesar & menghitung porsi', () {
      final d = WibTime.wall(2026, 12, 8, 12, 0);
      final txs = [
        _tx(id: 1, type: TxType.expense, amount: 30000, categoryId: 1, categoryName: 'Makan', wall: d),
        _tx(id: 2, type: TxType.expense, amount: 70000, categoryId: 2, categoryName: 'Bensin', wall: d),
        _tx(id: 3, type: TxType.income, amount: 200000, categoryId: 3, categoryName: 'Gaji', wall: d),
      ];
      final cats = FinanceCalculator.categoryTotals(txs, TxType.expense);
      expect(cats.length, 2);
      expect(cats.first.name, 'Bensin');
      expect(cats.first.share, closeTo(0.7, 0.0001));
    });
  });

  group('Formatters & Security', () {
    test('Rupiah format dan parse', () {
      expect(Rupiah.format(150000), 'Rp150.000');
      expect(Rupiah.format(120000, withSign: true), '+Rp120.000');
      expect(Rupiah.format(-50000), '-Rp50.000');
      expect(Rupiah.parse('150.000'), 150000);
      expect(Rupiah.parse(''), isNull);
    });

    test('PIN hash dan verifikasi', () {
      final salt = SecurityService.generateSalt();
      final hash = SecurityService.hashPin('123456', salt);
      expect(SecurityService.verifyPin('123456', hash, salt), isTrue);
      expect(SecurityService.verifyPin('654321', hash, salt), isFalse);
    });
  });
}
