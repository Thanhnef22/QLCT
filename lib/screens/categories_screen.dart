import 'package:flutter/material.dart';

import '../auth/auth_service.dart';
import '../finance/finance_models.dart';
import '../finance/finance_repository.dart';
import '../finance/finance_visuals.dart';
import '../widgets/app_dock.dart';
import '../widgets/app_header.dart';
import '../widgets/category_avatar.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/finance_card.dart';
import '../widgets/segmented_pill.dart';
import '../widgets/state_panel.dart';

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({this.repository, super.key});
  final FinanceRepository? repository;

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  late final FinanceRepository _repository =
      widget.repository ?? AuthScope.finance(context);
  late Stream<List<FinanceCategory>> _categories = _repository
      .watchCategories();
  String _type = 'expense';

  void _retry() => setState(() {
    _categories = _repository.watchCategories();
  });

  Future<void> _showForm([FinanceCategory? category]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => _CategoryDialog(
        repository: _repository,
        category: category,
        type: _type,
      ),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Đã lưu danh mục.')));
    }
  }

  Future<void> _delete(FinanceCategory category) async {
    final confirmed = await confirmDelete(
      context,
      title: 'Xóa danh mục?',
      message:
          'Xóa “${category.name}”? Danh mục đang dùng trong giao dịch hoặc ngân sách sẽ không thể xóa.',
    );
    if (!confirmed) return;
    try {
      await _repository.deleteCategory(category.id);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Đã xóa danh mục.')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(financeErrorMessage(error))));
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: innerAppBar(context, 'Danh mục'),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: SegmentedPill<String>(
            options: const {'expense': 'Chi tiêu', 'income': 'Thu nhập'},
            selected: _type,
            onSelected: (value) => setState(() => _type = value),
          ),
        ),
        Expanded(
          child: StreamBuilder<List<FinanceCategory>>(
            stream: _categories,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: StatePanel(
                    type: StatePanelType.error,
                    onAction: _retry,
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final items = snapshot.data!
                  .where((item) => item.type == _type)
                  .toList();
              if (items.isEmpty) {
                return const MessagePanel(
                  icon: Icons.category_outlined,
                  title: 'Chưa có danh mục',
                  message: 'Thêm danh mục để phân loại giao dịch.',
                );
              }
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 104),
                children: [
                  FinanceCard.list(
                    child: Column(
                      children: [
                        for (final (index, item) in items.indexed) ...[
                          if (index > 0)
                            const Divider(indent: 74, endIndent: 16),
                          ListTile(
                            contentPadding: const EdgeInsets.fromLTRB(
                              16,
                              4,
                              4,
                              4,
                            ),
                            horizontalTitleGap: 12,
                            leading: CategoryAvatar(
                              icon: item.icon,
                              color: item.color,
                            ),
                            title: Text(item.name),
                            trailing: PopupMenuButton<String>(
                              tooltip: 'Tùy chọn danh mục',
                              onSelected: (value) => value == 'edit'
                                  ? _showForm(item)
                                  : _delete(item),
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text('Chỉnh sửa'),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text('Xóa'),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    ),
    floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    floatingActionButton: DockButton(
      icon: Icons.add_rounded,
      label: 'Thêm danh mục',
      onPressed: _showForm,
    ),
  );
}

class _CategoryDialog extends StatefulWidget {
  const _CategoryDialog({
    required this.repository,
    required this.category,
    required this.type,
  });
  final FinanceRepository repository;
  final FinanceCategory? category;
  final String type;

  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  static const _iconNames = {
    'category': 'Chung',
    'restaurant': 'Ăn uống',
    'local_cafe': 'Cà phê',
    'shopping_bag': 'Mua sắm',
    'directions_car': 'Di chuyển',
    'movie': 'Giải trí',
    'receipt_long': 'Hóa đơn',
    'medical_services': 'Sức khỏe',
    'school': 'Giáo dục',
    'payments': 'Tiền lương',
    'redeem': 'Quà tặng',
    'trending_up': 'Đầu tư',
    'storefront': 'Kinh doanh',
    'more_horiz': 'Khác',
  };
  static const _colorNames = {
    '#84939A': 'Xám',
    '#FF796B': 'Cam san hô',
    '#18B892': 'Xanh lá',
    '#F5B84B': 'Vàng',
    '#6584D8': 'Xanh dương',
    '#9D73C5': 'Tím',
  };
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.category?.name ?? '');
  late String _icon = widget.category?.icon ?? 'category';
  late final _initialColor = widget.category?.color ?? '#84939A';
  late String _color = _initialColor;
  late String _type = widget.category?.type ?? widget.type;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate() || _busy) return;
    setState(() => _busy = true);
    try {
      await widget.repository.saveCategory(
        id: widget.category?.id,
        name: _name.text,
        type: _type,
        icon: _icon,
        color: _color,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(financeErrorMessage(error))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.category == null ? 'Thêm danh mục' : 'Sửa danh mục'),
    content: SizedBox(
      width: double.maxFinite,
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
                controller: _name,
                autofocus: true,
                maxLength: 40,
                decoration: const InputDecoration(labelText: 'Tên danh mục'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Vui lòng nhập tên danh mục.'
                    : null,
              ),
              const SizedBox(height: 10),
              SegmentedPill<String>(
                options: const {'expense': 'Chi tiêu', 'income': 'Thu nhập'},
                selected: _type,
                onSelected: _busy
                    ? null
                    : (value) => setState(() => _type = value),
              ),
              const SizedBox(height: 10),
              Text('Biểu tượng', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 4),
              Wrap(
                children: [
                  for (final MapEntry(key: icon, value: name)
                      in _iconNames.entries)
                    IconButton(
                      tooltip: name,
                      isSelected: icon == _icon,
                      style: IconButton.styleFrom(
                        backgroundColor: icon == _icon
                            ? Theme.of(context).colorScheme.primaryContainer
                            : null,
                        foregroundColor: icon == _icon
                            ? Theme.of(context).colorScheme.onPrimaryContainer
                            : null,
                      ),
                      onPressed: () => setState(() => _icon = icon),
                      icon: Icon(financeIcon(icon)),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text('Màu sắc', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 4),
              Wrap(
                children: [
                  // Giữ màu hiện có của danh mục mặc định trong lựa chọn.
                  for (final color in {..._colorNames.keys, _initialColor})
                    IconButton(
                      tooltip: _colorNames[color] ?? 'Màu hiện tại',
                      isSelected: color == _color,
                      onPressed: () => setState(() => _color = color),
                      icon: Icon(
                        color == _color ? Icons.check_circle : Icons.circle,
                        color: financeColor(color),
                        size: 30,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.pop(context),
        child: const Text('Hủy'),
      ),
      FilledButton(
        onPressed: _busy ? null : _save,
        child: Text(_busy ? 'Đang lưu...' : 'Lưu'),
      ),
    ],
  );
}
