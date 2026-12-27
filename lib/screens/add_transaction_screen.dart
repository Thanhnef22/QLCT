import 'package:flutter/material.dart';

import '../app/app_theme.dart';
import '../auth/auth_service.dart';
import '../finance/finance_format.dart';
import '../finance/finance_models.dart';
import '../finance/finance_repository.dart';
import '../widgets/app_header.dart';
import '../widgets/category_avatar.dart';
import '../widgets/finance_card.dart';
import '../widgets/section_title.dart';
import '../widgets/segmented_pill.dart';
import '../widgets/state_panel.dart';

class AddTransactionScreen extends StatefulWidget {
  const AddTransactionScreen({this.transactionId, this.repository, super.key});

  final String? transactionId;
  final FinanceRepository? repository;

  @override
  State<AddTransactionScreen> createState() => _AddTransactionScreenState();
}

class _AddTransactionScreenState extends State<AddTransactionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  late final FinanceRepository _repository =
      widget.repository ?? AuthScope.finance(context);
  late Stream<List<FinanceCategory>> _categories = _repository
      .watchCategories();
  Stream<FinanceTransaction?>? _transaction;
  String _type = 'expense';
  String? _categoryId;
  DateTime? _date;
  bool _loaded = false;
  bool _busy = false;
  bool _dateError = false;

  void _retryCategories() => setState(() {
    _categories = _repository.watchCategories();
  });

  void _retryTransaction() => setState(() {
    _transaction = _repository.watchTransaction(widget.transactionId!);
  });

  @override
  void initState() {
    super.initState();
    if (widget.transactionId != null) {
      _transaction = _repository.watchTransaction(widget.transactionId!);
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _fill(FinanceTransaction item) {
    if (_loaded) return;
    _loaded = true;
    _amount.text = groupThousands(item.amount.toString());
    _note.text = item.note;
    _type = item.type;
    _categoryId = item.categoryId;
    _date = item.date;
  }

  Future<void> _chooseDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _date ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (date != null && mounted) _setDate(date);
  }

  bool _isDate(DateTime day) =>
      _date != null && formatDate(_date!) == formatDate(day);

  void _setDate(DateTime date) => setState(() {
    _date = date;
    _dateError = false;
  });

  Future<void> _save() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    final valid = _formKey.currentState!.validate();
    setState(() => _dateError = _date == null);
    if (!valid || _date == null || _categoryId == null) return;
    setState(() => _busy = true);
    try {
      await _repository.saveTransaction(
        id: widget.transactionId,
        amount: parseVnd(_amount.text)!,
        categoryId: _categoryId!,
        date: _date!,
        note: _note.text,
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
  Widget build(BuildContext context) {
    if (_transaction == null) return _buildScaffold();
    return StreamBuilder<FinanceTransaction?>(
      stream: _transaction,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: StatePanel(
                type: StatePanelType.error,
                onAction: _retryTransaction,
              ),
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final item = snapshot.data;
        if (item == null) {
          return Scaffold(
            appBar: innerAppBar(context, 'Sửa giao dịch'),
            body: MessagePanel(
              icon: Icons.receipt_long_outlined,
              title: 'Giao dịch không còn tồn tại',
              message: 'Có thể giao dịch đã bị xóa trên thiết bị khác.',
              actionLabel: 'Quay lại',
              actionIcon: Icons.arrow_back_rounded,
              onAction: () => Navigator.pop(context),
            ),
          );
        }
        _fill(item);
        return _buildScaffold();
      },
    );
  }

  Widget _buildScaffold() => Scaffold(
    appBar: innerAppBar(
      context,
      widget.transactionId == null ? 'Thêm giao dịch' : 'Sửa giao dịch',
    ),
    body: StreamBuilder<List<FinanceCategory>>(
      stream: _categories,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: StatePanel(
              type: StatePanelType.error,
              onAction: _retryCategories,
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final categories = snapshot.data!
            .where((item) => item.type == _type)
            .toList();
        final now = DateTime.now();
        final quickDays = [
          DateTime(now.year, now.month, now.day),
          DateTime(now.year, now.month, now.day - 1),
        ];
        return Form(
          key: _formKey,
          child: Column(
            children: [
              // Dựng sẵn mọi ô để kiểm tra lỗi được cả khi bàn phím che bớt.
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SegmentedPill<String>(
                        options: const {
                          'expense': 'Chi tiêu',
                          'income': 'Thu nhập',
                        },
                        selected: _type,
                        onSelected: _busy
                            ? null
                            : (value) => setState(() {
                                if (_type != value) _categoryId = null;
                                _type = value;
                              }),
                      ),
                      const SizedBox(height: 16),
                      _AmountField(controller: _amount, type: _type),
                      const SizedBox(height: 16),
                      const SectionTitle(title: 'Danh mục'),
                      _CategoryPicker(
                        key: ValueKey(_type),
                        categories: categories,
                        selected: _categoryId,
                        onSelected: _busy
                            ? null
                            : (value) => setState(() => _categoryId = value),
                      ),
                      const SizedBox(height: 16),
                      InkWell(
                        borderRadius: BorderRadius.circular(AppRadius.field),
                        onTap: _busy ? null : _chooseDate,
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: 'Ngày giao dịch',
                            suffixIcon: const Icon(
                              Icons.calendar_today_outlined,
                              size: 20,
                            ),
                            errorText: _dateError
                                ? 'Vui lòng chọn ngày giao dịch.'
                                : null,
                          ),
                          child: Text(
                            _date == null ? 'Chọn ngày' : formatDate(_date!),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final day in quickDays)
                            ChoiceChip(
                              label: Text(formatDay(day, now)),
                              selected: _isDate(day),
                              labelStyle: _isDate(day)
                                  ? Theme.of(context)
                                        .chipTheme
                                        .secondaryLabelStyle
                                  : null,
                              onSelected: _busy ? null : (_) => _setDate(day),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _note,
                        minLines: 1,
                        maxLines: 3,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Ghi chú',
                          hintText: 'Ví dụ: ăn trưa với đồng nghiệp',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _busy ? null : _save,
                    child: Text(_busy ? 'Đang lưu...' : 'Lưu giao dịch'),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

/// Số tiền là con số lớn nhất màn hình, nằm giữa như trên hóa đơn.
class _AmountField extends StatelessWidget {
  const _AmountField({required this.controller, required this.type});

  final TextEditingController controller;
  final String type;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final color = type == 'income' ? palette.income : palette.expense;
    const none = InputBorder.none;
    return FinanceCard(
      child: Column(
        children: [
          Text('Số tiền (₫)', style: text.bodySmall),
          TextFormField(
            controller: controller,
            keyboardType: TextInputType.number,
            inputFormatters: const [VndInputFormatter()],
            textAlign: TextAlign.center,
            style: text.displaySmall?.copyWith(fontSize: 44, color: color),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Vui lòng nhập số tiền.';
              }
              if (parseVnd(value) == null) return 'Số tiền phải lớn hơn 0.';
              return null;
            },
            errorBuilder: (context, message) => Center(
              child: Text(
                message,
                style: text.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ),
            decoration: InputDecoration(
              filled: false,
              border: none,
              enabledBorder: none,
              focusedBorder: none,
              errorBorder: none,
              focusedErrorBorder: none,
              contentPadding: const EdgeInsets.symmetric(vertical: 4),
              hintText: '0',
              hintStyle: text.displaySmall?.copyWith(
                fontSize: 44,
                color: color.withAlpha(90),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Lưới danh mục: chạm một lần là chọn, không cần mở danh sách thả xuống.
class _CategoryPicker extends StatelessWidget {
  const _CategoryPicker({
    required this.categories,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final List<FinanceCategory> categories;
  final String? selected;
  final ValueChanged<String>? onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FormField<String>(
      validator: (_) => categories.any((item) => item.id == selected)
          ? null
          : 'Vui lòng chọn danh mục.',
      builder: (field) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FinanceCard(
            padding: const EdgeInsets.all(8),
            child: categories.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(10),
                    child: Text(
                      'Chưa có danh mục cho loại giao dịch này.',
                      style: theme.textTheme.bodyMedium,
                    ),
                  )
                : LayoutBuilder(
                    builder: (context, constraints) => Wrap(
                      children: [
                        for (final item in categories)
                          SizedBox(
                            width: constraints.maxWidth / 4,
                            child: _CategoryOption(
                              category: item,
                              selected: item.id == selected,
                              onTap: onSelected == null
                                  ? null
                                  : () => onSelected!(item.id),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
          if (field.hasError && !categories.any((item) => item.id == selected))
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
              child: Text(
                field.errorText!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CategoryOption extends StatelessWidget {
  const _CategoryOption({
    required this.category,
    required this.selected,
    required this.onTap,
  });

  final FinanceCategory category;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? palette.actionWash : Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
            child: Column(
              children: [
                CategoryAvatar(icon: category.icon, color: category.color),
                const SizedBox(height: 6),
                Text(
                  category.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: selected
                        ? theme.colorScheme.onPrimaryContainer
                        : theme.colorScheme.onSurface,
                    fontWeight: selected ? FontWeight.w600 : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
