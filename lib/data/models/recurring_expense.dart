import '../../core/utils/wib_time.dart';

class RecurringExpenseModel {
  final int? id;
  final String name;
  final int amount;
  final int categoryId;
  final int dueDay; // 1..31
  final String method;
  final String note;
  final bool isActive;

  /// Format "YYYY-MM" (WIB), kosong jika belum pernah ditandai lunas.
  final String lastPaidMonth;
  final int createdAt;
  final int updatedAt;

  // Hasil JOIN dengan tabel categories
  final String? categoryName;
  final String? categoryIcon;

  const RecurringExpenseModel({
    this.id,
    required this.name,
    required this.amount,
    required this.categoryId,
    required this.dueDay,
    required this.method,
    this.note = '',
    this.isActive = true,
    this.lastPaidMonth = '',
    required this.createdAt,
    required this.updatedAt,
    this.categoryName,
    this.categoryIcon,
  });

  static String monthKeyOf(DateTime wall) =>
      '${wall.year.toString().padLeft(4, '0')}-${wall.month.toString().padLeft(2, '0')}';

  static String currentMonthKey() => monthKeyOf(WibTime.now());

  bool isPaidForMonth(String monthKey) => lastPaidMonth == monthKey;
  bool get isPaidThisMonth => isPaidForMonth(currentMonthKey());

  RecurringExpenseModel copyWith({
    int? id,
    String? name,
    int? amount,
    int? categoryId,
    int? dueDay,
    String? method,
    String? note,
    bool? isActive,
    String? lastPaidMonth,
    int? createdAt,
    int? updatedAt,
  }) =>
      RecurringExpenseModel(
        id: id ?? this.id,
        name: name ?? this.name,
        amount: amount ?? this.amount,
        categoryId: categoryId ?? this.categoryId,
        dueDay: dueDay ?? this.dueDay,
        method: method ?? this.method,
        note: note ?? this.note,
        isActive: isActive ?? this.isActive,
        lastPaidMonth: lastPaidMonth ?? this.lastPaidMonth,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        categoryName: categoryName,
        categoryIcon: categoryIcon,
      );

  factory RecurringExpenseModel.fromMap(Map<String, Object?> m) =>
      RecurringExpenseModel(
        id: m['id'] as int?,
        name: m['name'] as String,
        amount: (m['amount'] as num).toInt(),
        categoryId: (m['category_id'] as num).toInt(),
        dueDay: ((m['due_day'] as num?) ?? 1).toInt(),
        method: (m['method'] as String?) ?? 'Transfer Bank',
        note: (m['note'] as String?) ?? '',
        isActive: ((m['is_active'] as num?) ?? 1) == 1,
        lastPaidMonth: (m['last_paid_month'] as String?) ?? '',
        createdAt: ((m['created_at'] as num?) ?? 0).toInt(),
        updatedAt: ((m['updated_at'] as num?) ?? 0).toInt(),
        categoryName: m['category_name'] as String?,
        categoryIcon: m['category_icon'] as String?,
      );
}
