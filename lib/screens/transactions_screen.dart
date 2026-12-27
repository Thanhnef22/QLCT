import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/app_routes.dart';
import '../auth/auth_service.dart';
import '../finance/finance_format.dart';
import '../finance/finance_models.dart';
import '../finance/finance_repository.dart';
import '../finance/finance_rules.dart';
import '../finance/finance_statistics.dart';
import '../widgets/app_dock.dart';
import '../widgets/app_header.dart';
import '../widgets/section_title.dart';
import '../widgets/segmented_pill.dart';
import '../widgets/state_panel.dart';
import '../widgets/transaction_tile.dart';

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({this.repository, super.key});
  final FinanceRepository? repository;

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  late final FinanceRepository _repository =
      widget.repository ?? AuthScope.finance(context);
  late Stream<List<FinanceTransaction>> _transactions = _repository
      .watchTransactions();
  late final Stream<List<FinanceCategory>> _categories = _repository
      .watchCategories();
  final _search = TextEditingController();
  String? _type;
  String? _categoryId;
  DateTimeRange? _range;
  int? _minAmount;
  int? _maxAmount;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _retry() => setState(() {
    _transactions = _repository.watchTransactions();
  });

  Future<void> _openTransaction(String id) async {
    final deleted = await Navigator.pushNamed(
      context,
      AppRoutes.transactionDetail,
      arguments: id,
    );
    if (deleted == true && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Đã xóa giao dịch.')));
    }
  }

  int get _filterCount =>
      (_categoryId == null ? 0 : 1) +
      (_range == null ? 0 : 1) +
      (_minAmount == null && _maxAmount == null ? 0 : 1);

  void _clearFilters() => setState(() {
    _search.clear();
    _categoryId = null;
    _range = null;
    _minAmount = null;
    _maxAmount = null;
    _type = null;
  });

  Future<void> _showFilters() async {
    var categoryId = _categoryId;
    var range = _range;
    final min = TextEditingController(text: _minAmount?.toString() ?? '');
    final max = TextEditingController(text: _maxAmount?.toString() ?? '');
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (sheetContext) => StatefulBuilder(
          builder: (sheetContext, update) => Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              0,
              20,
              MediaQuery.viewInsetsOf(sheetContext).bottom + 20,
            ),
            child: ListView(
              shrinkWrap: true,
              children: [
                Text(
                  'Lọc giao dịch',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 18),
                StreamBuilder<List<FinanceCategory>>(
                  stream: _categories,
                  builder: (context, snapshot) =>
                      DropdownButtonFormField<String>(
                        initialValue:
                            snapshot.data?.any(
                                  (item) => item.id == categoryId,
                                ) ==
                                true
                            ? categoryId
                            : '',
                        decoration: const InputDecoration(
                          labelText: 'Danh mục',
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: '',
                            child: Text('Tất cả danh mục'),
                          ),
                          ...?snapshot.data?.map(
                            (item) => DropdownMenuItem(
                              value: item.id,
                              child: Text(item.name),
                            ),
                          ),
                        ],
                        onChanged: (value) => update(
                          () => categoryId = value == '' ? null : value,
                        ),
                      ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDateRangePicker(
                      context: sheetContext,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                      initialDateRange: range,
                    );
                    if (picked != null) update(() => range = picked);
                  },
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: Text(
                    range == null
                        ? 'Chọn khoảng thời gian'
                        : '${formatDate(range!.start)} – ${formatDate(range!.end)}',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: min,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: const InputDecoration(labelText: 'Từ (₫)'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: max,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: const InputDecoration(labelText: 'Đến (₫)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          setState(() {
                            _categoryId = null;
                            _range = null;
                            _minAmount = null;
                            _maxAmount = null;
                            _type = null;
                          });
                          Navigator.pop(sheetContext);
                        },
                        child: const Text('Đặt lại'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: () {
                          final low = int.tryParse(min.text);
                          final high = int.tryParse(max.text);
                          if (low != null && high != null && low > high) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Số tiền từ phải nhỏ hơn hoặc bằng số tiền đến.',
                                ),
                              ),
                            );
                            return;
                          }
                          setState(() {
                            _categoryId = categoryId;
                            _range = range;
                            _minAmount = low;
                            _maxAmount = high;
                          });
                          Navigator.pop(sheetContext);
                        },
                        child: const Text('Áp dụng'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    } finally {
      min.dispose();
      max.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBody: true,
    appBar: tabAppBar(context, 'Giao dịch'),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: 'Tìm giao dịch',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Badge(
                isLabelVisible: _filterCount > 0,
                label: Text('$_filterCount'),
                offset: const Offset(-4, 4),
                child: CircleButton(
                  icon: Icons.tune_rounded,
                  tooltip: 'Bộ lọc',
                  onPressed: _showFilters,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: SegmentedPill<String?>(
            options: const {
              null: 'Tất cả',
              'expense': 'Chi tiêu',
              'income': 'Thu nhập',
            },
            selected: _type,
            onSelected: (value) => setState(() => _type = value),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: StreamBuilder<List<FinanceTransaction>>(
            stream: _transactions,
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
              final items = filterTransactions(
                snapshot.data!,
                TransactionFilter(
                  search: _search.text,
                  type: _type,
                  categoryId: _categoryId,
                  from: _range?.start,
                  to: _range?.end,
                  minAmount: _minAmount,
                  maxAmount: _maxAmount,
                ),
              );
              if (snapshot.data!.isEmpty) {
                return MessagePanel(
                  icon: Icons.receipt_long_outlined,
                  title: 'Chưa có giao dịch',
                  message: 'Thêm khoản thu hoặc chi đầu tiên để bắt đầu.',
                  actionLabel: 'Thêm giao dịch',
                  onAction: () => openAddTransaction(context),
                );
              }
              if (items.isEmpty) {
                return MessagePanel(
                  icon: Icons.search_off_rounded,
                  title: 'Không tìm thấy giao dịch',
                  message: 'Thử từ khóa khác hoặc bỏ bớt điều kiện lọc.',
                  actionLabel: 'Xóa tìm kiếm và bộ lọc',
                  actionIcon: Icons.close_rounded,
                  onAction: _clearFilters,
                );
              }
              final days = groupByDay(items);
              return RefreshIndicator(
                onRefresh: _repository.refresh,
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, dockClearance),
                  itemCount: days.length,
                  itemBuilder: (context, index) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      children: [
                        SectionTitle(
                          title: formatDay(days[index].date, DateTime.now()),
                          trailing: _signed(days[index].net),
                        ),
                        TransactionGroup(
                          transactions: days[index].items,
                          onTap: _openTransaction,
                          showDate: false,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    ),
    bottomNavigationBar: const AppDock(current: AppTab.transactions),
  );
}

String _signed(int amount) => '${amount > 0 ? '+' : ''}${formatVnd(amount)}';
