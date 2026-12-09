import '../../core/utils/wib_time.dart';

enum SavingsEntryKind { deposit, withdraw }

extension SavingsEntryKindX on SavingsEntryKind {
  String get dbValue => this == SavingsEntryKind.deposit ? 'deposit' : 'withdraw';
  String get label => this == SavingsEntryKind.deposit ? 'Setor' : 'Tarik';
  static SavingsEntryKind parse(String v) =>
      v == 'deposit' ? SavingsEntryKind.deposit : SavingsEntryKind.withdraw;
}

class SavingsAccountModel {
  final int? id;
  final String name;
  final String bankOrPlace;
  final int targetAmount;
  final String icon;
  final int createdAt;
  final int updatedAt;

  /// Saldo terkini hasil agregasi dari tabel `savings_entries`.
  final int balance;
  final int entryCount;

  const SavingsAccountModel({
    this.id,
    required this.name,
    this.bankOrPlace = '',
    this.targetAmount = 0,
    this.icon = 'savings',
    required this.createdAt,
    required this.updatedAt,
    this.balance = 0,
    this.entryCount = 0,
  });

  double get targetRatio => targetAmount <= 0 ? 0 : balance / targetAmount;
  int get targetPercent => (targetRatio * 100).floor();
  int get targetRemaining =>
      (targetAmount - balance) <= 0 ? 0 : targetAmount - balance;

  SavingsAccountModel copyWith({
    int? id,
    String? name,
    String? bankOrPlace,
    int? targetAmount,
    String? icon,
    int? createdAt,
    int? updatedAt,
    int? balance,
    int? entryCount,
  }) =>
      SavingsAccountModel(
        id: id ?? this.id,
        name: name ?? this.name,
        bankOrPlace: bankOrPlace ?? this.bankOrPlace,
        targetAmount: targetAmount ?? this.targetAmount,
        icon: icon ?? this.icon,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        balance: balance ?? this.balance,
        entryCount: entryCount ?? this.entryCount,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'bank_or_place': bankOrPlace,
        'target_amount': targetAmount,
        'icon': icon,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  factory SavingsAccountModel.fromMap(Map<String, Object?> m) =>
      SavingsAccountModel(
        id: m['id'] as int?,
        name: m['name'] as String,
        bankOrPlace: (m['bank_or_place'] as String?) ?? '',
        targetAmount: ((m['target_amount'] as num?) ?? 0).toInt(),
        icon: (m['icon'] as String?) ?? 'savings',
        createdAt: ((m['created_at'] as num?) ?? 0).toInt(),
        updatedAt: ((m['updated_at'] as num?) ?? 0).toInt(),
        balance: ((m['balance'] as num?) ?? 0).toInt(),
        entryCount: ((m['entry_count'] as num?) ?? 0).toInt(),
      );
}

class SavingsEntryModel {
  final int? id;
  final int accountId;
  final SavingsEntryKind kind;
  final int amount;
  final int occurredAt;
  final String note;
  final int createdAt;

  const SavingsEntryModel({
    this.id,
    required this.accountId,
    required this.kind,
    required this.amount,
    required this.occurredAt,
    this.note = '',
    required this.createdAt,
  });

  bool get isDeposit => kind == SavingsEntryKind.deposit;
  int get signedAmount => isDeposit ? amount : -amount;
  DateTime get wallTime => WibTime.fromEpoch(occurredAt);

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'account_id': accountId,
        'kind': kind.dbValue,
        'amount': amount,
        'occurred_at': occurredAt,
        'note': note,
        'created_at': createdAt,
      };

  factory SavingsEntryModel.fromMap(Map<String, Object?> m) =>
      SavingsEntryModel(
        id: m['id'] as int?,
        accountId: (m['account_id'] as num).toInt(),
        kind: SavingsEntryKindX.parse(m['kind'] as String),
        amount: (m['amount'] as num).toInt(),
        occurredAt: (m['occurred_at'] as num).toInt(),
        note: (m['note'] as String?) ?? '',
        createdAt: ((m['created_at'] as num?) ?? 0).toInt(),
      );
}
