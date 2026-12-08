import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/category_icons.dart';
import '../../data/models/category.dart';
import '../../data/models/transaction.dart';
import '../../state/app_state.dart';

class CategoryManagementScreen extends StatefulWidget {
  final TxType initialType;
  const CategoryManagementScreen({super.key, this.initialType = TxType.expense});

  @override
  State<CategoryManagementScreen> createState() =>
      _CategoryManagementScreenState();
}

class _CategoryManagementScreenState extends State<CategoryManagementScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialType == TxType.income ? 0 : 1,
    );
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  TxType get _activeType =>
      _tabs.index == 0 ? TxType.income : TxType.expense;

  Future<void> _openEditor({CategoryModel? existing}) async {
    final type = existing?.type ?? _activeType;
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    var selectedIcon = existing?.icon ?? 'other';
    final formKey = GlobalKey<FormState>();

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final cs = Theme.of(ctx).colorScheme;
          return Padding(
            padding: EdgeInsets.fromLTRB(
              Gap.page,
              0,
              Gap.page,
              MediaQuery.of(ctx).viewInsets.bottom + Gap.xl,
            ),
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    existing == null
                        ? 'Tambah Kategori ${type.label}'
                        : 'Ubah Kategori',
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
                  const SizedBox(height: Gap.lg),
                  TextFormField(
                    controller: nameCtrl,
                    autofocus: true,
                    textCapitalization: TextCapitalization.sentences,
                    maxLength: 36,
                    decoration: const InputDecoration(
                      labelText: 'Nama kategori',
                      hintText: 'Contoh: Kopi, Parkir, Komisi',
                      counterText: '',
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Nama kategori tidak boleh kosong';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: Gap.lg),
                  Text(
                    'Pilih Ikon',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: ctx.fc.muted,
                    ),
                  ),
                  const SizedBox(height: Gap.sm),
                  SizedBox(
                    height: 168,
                    child: GridView.builder(
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 6,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                      ),
                      itemCount: CategoryIcons.keys.length,
                      itemBuilder: (_, i) {
                        final key = CategoryIcons.keys[i];
                        final active = key == selectedIcon;
                        return Material(
                          color: active ? cs.primary : cs.surfaceContainer,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                            onTap: () =>
                                setSheetState(() => selectedIcon = key),
                            child: Icon(
                              CategoryIcons.of(key),
                              size: 20,
                              color: active
                                  ? cs.onPrimary
                                  : cs.onSurfaceVariant,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: Gap.lg),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () async {
                        if (!(formKey.currentState?.validate() ?? false)) return;
                        final app = ctx.read<AppState>();
                        try {
                          if (existing == null) {
                            await app.addCategory(
                              name: nameCtrl.text.trim(),
                              type: type,
                              icon: selectedIcon,
                            );
                          } else {
                            await app.updateCategory(existing.copyWith(
                              name: nameCtrl.text.trim(),
                              icon: selectedIcon,
                            ));
                          }
                          if (ctx.mounted) Navigator.pop(ctx, true);
                        } catch (e) {
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(
                                content: Text(
                                    e.toString().replaceFirst('Bad state: ', '')),
                              ),
                            );
                          }
                        }
                      },
                      child: Text(existing == null ? 'Tambah' : 'Simpan'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    nameCtrl.dispose();
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(existing == null
              ? 'Kategori berhasil ditambahkan'
              : 'Kategori berhasil diperbarui'),
        ),
      );
    }
  }

  Future<void> _confirmDelete(CategoryModel cat) async {
    final app = context.read<AppState>();
    final used = await app.catRepo.usageCount(cat.id!);
    if (!mounted) return;
    final fallbackName = cat.type == TxType.income
        ? 'Pemasukan lainnya'
        : 'Pengeluaran lainnya';
    final ok = await showDialog<bool>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: const Text('Hapus kategori?'),
        content: Text(
          used > 0
              ? 'Kategori "${cat.name}" dipakai oleh $used transaksi. Seluruh transaksi tersebut akan dipindahkan ke "$fallbackName".'
              : 'Kategori "${cat.name}" akan dihapus permanen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: context.fc.expense,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dCtx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      final moved = await app.deleteCategory(cat);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(moved > 0
                ? 'Kategori dihapus ($moved transaksi dipindah ke $fallbackName)'
                : 'Kategori dihapus'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final incomeCats = app.categoriesOf(TxType.income);
    final expenseCats = app.categoriesOf(TxType.expense);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kelola Kategori'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Pemasukan'),
            Tab(text: 'Pengeluaran'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _CategoryList(
            items: incomeCats,
            accent: context.fc.income,
            tint: context.fc.incomeContainer,
            onEdit: (c) => _openEditor(existing: c),
            onDelete: _confirmDelete,
          ),
          _CategoryList(
            items: expenseCats,
            accent: context.fc.expense,
            tint: context.fc.expenseContainer,
            onEdit: (c) => _openEditor(existing: c),
            onDelete: _confirmDelete,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Kategori Baru'),
      ),
    );
  }
}

class _CategoryList extends StatelessWidget {
  final List<CategoryModel> items;
  final Color accent;
  final Color tint;
  final ValueChanged<CategoryModel> onEdit;
  final ValueChanged<CategoryModel> onDelete;

  const _CategoryList({
    required this.items,
    required this.accent,
    required this.tint,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.only(top: Gap.sm, bottom: 96),
      itemCount: items.length,
      separatorBuilder: (_, _) => const Divider(indent: 72),
      itemBuilder: (context, index) {
        final cat = items[index];
        return ListTile(
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Icon(CategoryIcons.of(cat.icon), color: accent, size: 20),
          ),
          title: Text(cat.name),
          subtitle: cat.isFallback ? const Text('Kategori bawaan utama') : null,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Ubah',
                icon: const Icon(Icons.edit_outlined, size: 20),
                onPressed: () => onEdit(cat),
              ),
              if (!cat.isFallback)
                IconButton(
                  tooltip: 'Hapus',
                  icon: Icon(Icons.delete_outline_rounded,
                      size: 20, color: context.fc.expense),
                  onPressed: () => onDelete(cat),
                ),
            ],
          ),
        );
      },
    );
  }
}
