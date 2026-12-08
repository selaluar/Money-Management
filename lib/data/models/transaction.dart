import '../../core/utils/wib_time.dart';

enum TxType { income, expense }

extension TxTypeX on TxType {
  String get dbValue => this == TxType.income ? 'income' : 'expense';
  String get label => this == TxType.income ? 'Pemasukan' : 'Pengeluaran';
  static TxType parse(String v) =>
      v == 'income' ? TxType.income : TxType.expense;
}

class TransactionModel {
  final int? id;
  final TxType type;

  /// Nominal dalam Rupiah (bilangan bulat, selalu > 0).
  final int amount;
  final int categoryId;

  /// Epoch milidetik (UTC asli).
  final int occurredAt;
  final String method;
  final String note;
  final int createdAt;
  final int updatedAt;

  // Field tampilan hasil JOIN.
  final String? categoryName;
  final String? categoryIcon;

  const TransactionModel({
    this.id,
    required this.type,
    required this.amount,
    required this.categoryId,
    required this.occurredAt,
    required this.method,
    this.note = '',
    required this.createdAt,
    required this.updatedAt,
    this.categoryName,
    this.categoryIcon,
  });

  DateTime get wallTime => WibTime.fromEpoch(occurredAt);
  int get dayNumber => WibTime.dayNumber(occurredAt);
  bool get isIncome => type == TxType.income;

  /// Nilai bertanda: + untuk pemasukan, - untuk pengeluaran.
  int get signedAmount => isIncome ? amount : -amount;

  TransactionModel copyWith({
    int? id,
    TxType? type,
    int? amount,
    int? categoryId,
    int? occurredAt,
    String? method,
    String? note,
    int? createdAt,
    int? updatedAt,
  }) =>
      TransactionModel(
        id: id ?? this.id,
        type: type ?? this.type,
        amount: amount ?? this.amount,
        categoryId: categoryId ?? this.categoryId,
        occurredAt: occurredAt ?? this.occurredAt,
        method: method ?? this.method,
        note: note ?? this.note,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        categoryName: categoryName,
        categoryIcon: categoryIcon,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'type': type.dbValue,
        'amount': amount,
        'category_id': categoryId,
        'occurred_at': occurredAt,
        'method': method,
        'note': note,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  factory TransactionModel.fromMap(Map<String, Object?> m) => TransactionModel(
        id: m['id'] as int?,
        type: TxTypeX.parse(m['type'] as String),
        amount: (m['amount'] as num).toInt(),
        categoryId: (m['category_id'] as num).toInt(),
        occurredAt: (m['occurred_at'] as num).toInt(),
        method: (m['method'] as String?) ?? '',
        note: (m['note'] as String?) ?? '',
        createdAt: (m['created_at'] as num).toInt(),
        updatedAt: (m['updated_at'] as num).toInt(),
        categoryName: m['category_name'] as String?,
        categoryIcon: m['category_icon'] as String?,
      );
}

/// Metode penerimaan/pembayaran yang tersedia.
class PaymentMethods {
  PaymentMethods._();
  static const cash = 'Tunai';
  static const all = <String>[
    'Tunai',
    'Transfer Bank',
    'E-Wallet',
    'QRIS',
    'Kartu Debit',
    'Kartu Kredit',
    'Lainnya',
  ];
}
