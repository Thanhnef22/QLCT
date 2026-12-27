import 'package:flutter/material.dart';

import '../app/app_theme.dart';
import '../finance/finance_format.dart';
import '../finance/finance_models.dart';
import '../finance/finance_repository.dart';
import '../finance/finance_rules.dart';
import '../widgets/app_dock.dart';
import '../widgets/app_header.dart';
import '../widgets/category_avatar.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/finance_card.dart';
import '../widgets/money_text.dart';
import '../widgets/progress_track.dart';
import '../widgets/section_title.dart';
import '../widgets/state_panel.dart';

class BudgetsScreen extends StatefulWidget {
  const BudgetsScreen({this.repository, this.initialMonth, super.key});
  final FinanceRepository? repository;
  final DateTime? initialMonth;

  @override
  State<BudgetsScreen> createState() => _BudgetsScreenState();
}

class _BudgetsScreenState extends State<BudgetsScreen> {
  late final FinanceRepository _repository =
      widget.repository ?? FinanceRepository();
  late Stream<List<FinanceBudget>> _budgets = _repository.watchBudgets();
  late Stream<List<FinanceTransaction>> _transactions = _repository
      .watchTransactions();
  late final Stream<List<FinanceCategory>> _categories = _repository
      .watchCategories();
  late DateTime _month = DateTime(
    (widget.initialMonth ?? DateTime.now()).year,
    (widget.initialMonth ?? DateTime.now()).month,
  );

  void _retry() => setState(() {
    _budgets = _repository.watchBudgets();
    _transactions = _repository.watchTransactions();
  });

  void _changeMonth(int delta) =>
      setState(() => _month = DateTime(_month.year, _month.month + delta));

  Future<void> _showForm([FinanceBudget? budget]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => _BudgetDialog(
        repository: _repository,
        categories: _categories,
        month: monthKey(_month),
        budget: budget,
      ),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Đã lưu ngân sách.')));
    }
  }

  Future<void> _delete(FinanceBudget budget) async {
    final confirmed = await confirmDelete(
      context,
      title: 'Xóa ngân sách?',
      message:
          'Xóa ngân sách “${budget.categoryName}” trong ${formatMonth(_month)}?',
    );
    if (!confirmed) return;
    try {
      await _repository.deleteBudget(budget.id);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Đã xóa ngân sách.')));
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
    appBar: innerAppBar(context, 'Ngân sách'),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                tooltip: 'Tháng trước',
                onPressed: () => _changeMonth(-1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Text(
                formatMonth(_month),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              IconButton(
                tooltip: 'Tháng sau',
                onPressed: () => _changeMonth(1),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<List<FinanceBudget>>(
            stream: _budgets,
            builder: (context, budgetSnapshot) {
              if (budgetSnapshot.hasError) {
                return Center(
                  child: StatePanel(
                    type: StatePanelType.error,
                    onAction: _retry,
                  ),
                );
              }
              if (!budgetSnapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              return StreamBuilder<List<FinanceTransaction>>(
                stream: _transactions,
                builder: (context, transactionSnapshot) {
                  if (transactionSnapshot.hasError) {
                    return Center(
                      child: StatePanel(
                        type: StatePanelType.error,
                        onAction: _retry,
                      ),
                    );
                  }
                  if (!transactionSnapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final budgets = budgetSnapshot.data!
                      .where((item) => item.month == monthKey(_month))
                      .toList();
                  final transactions = transactionSnapshot.data!;
                  if (budgets.isEmpty) {
                    return MessagePanel(
                      icon: Icons.account_balance_wallet_outlined,
                      title: 'Chưa có ngân sách',
                      message:
                          'Đặt hạn mức cho từng danh mục trong ${formatMonth(_month)}.',
                    );
                  }
                  final spent = budgets.fold<int>(
                    0,
                    (sum, budget) => sum + spentForBudget(transactions, budget),
                  );
                  final limit = budgets.fold<int>(
                    0,
                    (sum, budget) => sum + budget.limitAmount,
                  );
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 104),
                    children: [
                      _BudgetTotal(spent: spent, limit: limit),
                      const SizedBox(height: 16),
                      const SectionTitle(title: 'Theo danh mục'),
                      const SizedBox(height: 4),
                      StreamBuilder<List<FinanceCategory>>(
                        stream: _categories,
                        builder: (context, categorySnapshot) {
                          final categories = {
                            for (final category
                                in categorySnapshot.data ?? <FinanceCategory>[])
                              category.id: category,
                          };
                          return FinanceCard.list(
                            child: Column(
                              children: [
                                for (final (index, budget)
                                    in budgets.indexed) ...[
                                  if (index > 0) const Divider(indent: 74, endIndent: 16),
                                  _BudgetRow(
                                    budget: budget,
                                    category: categories[budget.categoryId],
                                    spent: spentForBudget(
                                      transactions,
                                      budget,
                                    ),
                                    onEdit: () => _showForm(budget),
                                    onDelete: () => _delete(budget),
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ],
    ),
    floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    floatingActionButton: DockButton(
      icon: Icons.add_rounded,
      label: 'Tạo ngân sách',
      onPressed: _showForm,
    ),
  );
}

class _BudgetTotal extends StatelessWidget {
  const _BudgetTotal({required this.spent, required this.limit});

  final int spent;
  final int limit;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final over = spent > limit;
    return FinanceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            over ? 'Đã vượt tổng ngân sách' : 'Còn được chi',
            style: text.bodyMedium,
          ),
          const SizedBox(height: 2),
          MoneyText(
            (limit - spent).abs(),
            style: text.headlineLarge?.copyWith(
              color: over ? AppPalette.of(context).expense : null,
            ),
          ),
          const SizedBox(height: 14),
          ProgressTrack(
            value: spent / limit,
            color: AppPalette.of(context).budgetFill(
              budgetStatus(spent, limit),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Đã dùng ${formatVnd(spent)} / ${formatVnd(limit)}',
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _BudgetRow extends StatelessWidget {
  const _BudgetRow({
    required this.budget,
    required this.category,
    required this.spent,
    required this.onEdit,
    required this.onDelete,
  });

  final FinanceBudget budget;
  final FinanceCategory? category;
  final int spent;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final limit = budget.limitAmount;
    final status = budgetStatus(spent, limit);
    final palette = AppPalette.of(context);
    final label = switch (status) {
      BudgetStatus.safe => 'An toàn',
      BudgetStatus.warning => 'Sắp vượt',
      BudgetStatus.exceeded => spent == limit ? 'Đã dùng hết' : 'Đã vượt',
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 4, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CategoryAvatar(
                icon: category?.icon ?? 'category',
                color: category?.color ?? '#84939A',
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category?.name ?? budget.categoryName,
                      style: text.titleMedium,
                    ),
                    Text(
                      label,
                      style: text.labelMedium?.copyWith(
                        color: palette.budgetText(status),
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Tùy chọn ngân sách',
                onSelected: (value) => value == 'edit' ? onEdit() : onDelete(),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Chỉnh sửa')),
                  PopupMenuItem(value: 'delete', child: Text('Xóa')),
                ],
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 12, right: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ProgressTrack(
                  value: spent / limit,
                  color: palette.budgetFill(status),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        spent > limit
                            ? 'Vượt ${formatVnd(spent - limit)}'
                            : 'Còn ${formatVnd(limit - spent)}',
                        style: text.labelMedium,
                      ),
                    ),
                    Text('${spent * 100 ~/ limit}%', style: text.labelMedium),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'Đã dùng ${formatVnd(spent)} / ${formatVnd(limit)}',
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BudgetDialog extends StatefulWidget {
  const _BudgetDialog({
    required this.repository,
    required this.categories,
    required this.month,
    this.budget,
  });
  final FinanceRepository repository;
  final Stream<List<FinanceCategory>> categories;
  final String month;
  final FinanceBudget? budget;

  @override
  State<_BudgetDialog> createState() => _BudgetDialogState();
}

class _BudgetDialogState extends State<_BudgetDialog> {
  final _form = GlobalKey<FormState>();
  late Stream<List<FinanceCategory>> _categories = widget.categories;
  late final _amount = TextEditingController(
    text: groupThousands(widget.budget?.limitAmount.toString() ?? ''),
  );
  late String? _categoryId = widget.budget?.categoryId;
  bool _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate() || _busy || _categoryId == null) return;
    setState(() => _busy = true);
    try {
      await widget.repository.saveBudget(
        id: widget.budget?.id,
        categoryId: _categoryId!,
        month: widget.month,
        limitAmount: parseVnd(_amount.text)!,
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
    title: Text(widget.budget == null ? 'Tạo ngân sách' : 'Sửa ngân sách'),
    content: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Tháng ${widget.month.substring(5)}/${widget.month.substring(0, 4)}',
          ),
          const SizedBox(height: 14),
          StreamBuilder<List<FinanceCategory>>(
            stream: _categories,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return TextButton(
                  onPressed: () => setState(() {
                    _categories = widget.repository.watchCategories();
                  }),
                  child: const Text('Không thể tải danh mục. Thử lại'),
                );
              }
              if (!snapshot.hasData) return const CircularProgressIndicator();
              final items = snapshot.data!
                  .where((item) => item.type == 'expense')
                  .toList();
              return DropdownButtonFormField<String>(
                initialValue: items.any((item) => item.id == _categoryId)
                    ? _categoryId
                    : null,
                decoration: const InputDecoration(
                  labelText: 'Danh mục chi tiêu',
                ),
                items: items
                    .map(
                      (item) => DropdownMenuItem(
                        value: item.id,
                        child: Text(item.name),
                      ),
                    )
                    .toList(),
                onChanged: widget.budget != null || _busy
                    ? null
                    : (value) => setState(() => _categoryId = value),
                validator: (value) =>
                    value == null ? 'Vui lòng chọn danh mục.' : null,
              );
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _amount,
            keyboardType: TextInputType.number,
            inputFormatters: const [VndInputFormatter()],
            decoration: const InputDecoration(
              labelText: 'Hạn mức',
              suffixText: '₫',
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Vui lòng nhập hạn mức.'
                : parseVnd(value) == null
                ? 'Hạn mức phải lớn hơn 0.'
                : null,
          ),
        ],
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
