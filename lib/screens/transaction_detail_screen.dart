import 'package:flutter/material.dart';

import '../app/app_routes.dart';
import '../app/app_theme.dart';
import '../auth/auth_service.dart';
import '../finance/finance_format.dart';
import '../finance/finance_models.dart';
import '../finance/finance_repository.dart';
import '../widgets/app_dock.dart';
import '../widgets/app_header.dart';
import '../widgets/category_avatar.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/finance_card.dart';
import '../widgets/money_text.dart';
import '../widgets/state_panel.dart';
import '../widgets/ticket_divider.dart';

class TransactionDetailScreen extends StatefulWidget {
  const TransactionDetailScreen({
    required this.transactionId,
    this.repository,
    super.key,
  });
  final String transactionId;
  final FinanceRepository? repository;

  @override
  State<TransactionDetailScreen> createState() =>
      _TransactionDetailScreenState();
}

class _TransactionDetailScreenState extends State<TransactionDetailScreen> {
  late final FinanceRepository _repository =
      widget.repository ?? AuthScope.finance(context);
  late Stream<FinanceTransaction?> _transaction = _repository.watchTransaction(
    widget.transactionId,
  );
  bool _deleting = false;

  void _retry() => setState(() {
    _transaction = _repository.watchTransaction(widget.transactionId);
  });

  Future<void> _delete() async {
    final confirmed = await confirmDelete(
      context,
      title: 'Xóa giao dịch?',
      message: 'Giao dịch sẽ bị xóa vĩnh viễn.',
    );
    if (!confirmed || !mounted) return;
    setState(() => _deleting = true);
    try {
      await _repository.deleteTransaction(widget.transactionId);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(financeErrorMessage(error))));
      }
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  Future<void> _edit() async {
    final saved = await Navigator.pushNamed(
      context,
      AppRoutes.addTransaction,
      arguments: widget.transactionId,
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Đã lưu giao dịch.')));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: innerAppBar(context, 'Chi tiết giao dịch'),
    body: StreamBuilder<FinanceTransaction?>(
      stream: _transaction,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: StatePanel(type: StatePanelType.error, onAction: _retry),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final item = snapshot.data;
        if (item == null) {
          return const MessagePanel(
            icon: Icons.receipt_long_outlined,
            title: 'Giao dịch không còn tồn tại',
            message: 'Có thể giao dịch đã bị xóa trên thiết bị khác.',
          );
        }
        final income = item.type == 'income';
        final palette = AppPalette.of(context);
        final text = Theme.of(context).textTheme;
        return Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  Center(
                    child: CategoryAvatar(
                      icon: item.categoryIcon,
                      color: item.categoryColor,
                      size: 64,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    income ? 'Khoản thu' : 'Khoản chi',
                    textAlign: TextAlign.center,
                    style: text.bodyMedium,
                  ),
                  const SizedBox(height: 4),
                  MoneyText(
                    item.amount,
                    sign: income ? '+' : '-',
                    alignment: Alignment.center,
                    style: text.displaySmall?.copyWith(
                      color: income ? palette.income : palette.expense,
                    ),
                  ),
                  const SizedBox(height: 24),
                  FinanceCard.list(
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text('Thông tin', style: text.titleLarge),
                          ),
                        ),
                        const TicketDivider(),
                        _DetailRow(label: 'Danh mục', value: item.categoryName),
                        const Divider(indent: 18, endIndent: 18),
                        _DetailRow(label: 'Ngày', value: formatDate(item.date)),
                        if (item.note.isNotEmpty) ...[
                          const Divider(indent: 18, endIndent: 18),
                          _DetailRow(label: 'Ghi chú', value: item.note),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error,
                    ),
                    onPressed: _deleting ? null : _delete,
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: Text(_deleting ? 'Đang xóa...' : 'Xóa giao dịch'),
                  ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: DockButton(
                icon: Icons.edit_outlined,
                label: 'Chỉnh sửa giao dịch',
                onPressed: _deleting ? null : _edit,
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 88,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: theme.textTheme.labelLarge,
            ),
          ),
        ],
      ),
    );
  }
}
