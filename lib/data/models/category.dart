import 'transaction.dart';

class CategoryModel {
  final int? id;
  final String name;
  final TxType type;
  final String icon;

  /// Kategori bawaan "lainnya" tidak bisa dihapus karena menjadi
  /// penampung transaksi dari kategori yang dihapus.
  final bool isFallback;
  final int sortOrder;

  const CategoryModel({
    this.id,
    required this.name,
    required this.type,
    required this.icon,
    this.isFallback = false,
    this.sortOrder = 0,
  });

  CategoryModel copyWith({String? name, String? icon, int? sortOrder}) =>
      CategoryModel(
        id: id,
        name: name ?? this.name,
        type: type,
        icon: icon ?? this.icon,
        isFallback: isFallback,
        sortOrder: sortOrder ?? this.sortOrder,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'type': type.dbValue,
        'icon': icon,
        'is_fallback': isFallback ? 1 : 0,
        'sort_order': sortOrder,
      };

  factory CategoryModel.fromMap(Map<String, Object?> m) => CategoryModel(
        id: m['id'] as int?,
        name: m['name'] as String,
        type: TxTypeX.parse(m['type'] as String),
        icon: (m['icon'] as String?) ?? 'other',
        isFallback: ((m['is_fallback'] as num?) ?? 0) == 1,
        sortOrder: ((m['sort_order'] as num?) ?? 0).toInt(),
      );

  @override
  bool operator ==(Object other) => other is CategoryModel && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

class DefaultCategories {
  DefaultCategories._();

  static const income = <(String, String)>[
    ('Pendapatan pekerjaan', 'work'),
    ('Pendapatan kurir', 'courier'),
    ('Gaji', 'salary'),
    ('Bonus dan insentif', 'bonus'),
    ('Tip', 'tip'),
    ('Usaha', 'business'),
    ('Freelance', 'freelance'),
    ('Pemasukan lainnya', 'other'),
  ];

  static const expense = <(String, String)>[
    ('Makanan dan minuman', 'food'),
    ('Bensin', 'fuel'),
    ('Servis kendaraan', 'service'),
    ('Transportasi', 'transport'),
    ('Kebutuhan sehari-hari', 'groceries'),
    ('Kesehatan', 'health'),
    ('Pendidikan', 'education'),
    ('Internet dan pulsa', 'internet'),
    ('Tagihan bulanan', 'bills'),
    ('Hiburan', 'entertainment'),
    ('Belanja', 'shopping'),
    ('Pengeluaran lainnya', 'other'),
  ];

  static List<CategoryModel> all() {
    final list = <CategoryModel>[];
    for (var i = 0; i < income.length; i++) {
      list.add(CategoryModel(
        name: income[i].$1,
        icon: income[i].$2,
        type: TxType.income,
        isFallback: i == income.length - 1,
        sortOrder: i,
      ));
    }
    for (var i = 0; i < expense.length; i++) {
      list.add(CategoryModel(
        name: expense[i].$1,
        icon: expense[i].$2,
        type: TxType.expense,
        isFallback: i == expense.length - 1,
        sortOrder: i,
      ));
    }
    return list;
  }
}
