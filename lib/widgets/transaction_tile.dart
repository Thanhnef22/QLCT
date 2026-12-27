import 'package:flutter/material.dart';

import '../app/app_theme.dart';
import '../finance/finance_format.dart';
import '../finance/finance_models.dart';
import 'category_avatar.dart';
import 'finance_card.dart';

class TransactionTile extends StatelessWidget {
  const TransactionTile({
    required this.transaction,
    this.onTap,
    this.showDate = true,
    super.key,
  });

  final FinanceTransaction transaction;
  final VoidCallback? onTap;

  /// Tắt khi danh sách đã nhóm theo ngày.
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final palette = AppPalette.of(context);
    final income = transaction.type == 'income';
    final note = transaction.note.isEmpty
        ? (income ? 'Thu nhập' : 'Chi tiêu')
        : transaction.note;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            CategoryAvatar(
              icon: transaction.categoryIcon,
              color: transaction.categoryColor,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    transaction.categoryName,
                    style: textTheme.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    showDate
                        ? '${formatDate(transaction.date)} • $note'
                        : note,
                    style: textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 140),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    income ? 'Thu' : 'Chi',
                    style: textTheme.bodySmall?.copyWith(fontSize: 12),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${income ? '+' : '-'}${formatVnd(transaction.amount)}',
                      style: textTheme.labelLarge?.copyWith(
                        color: income ? palette.income : palette.expense,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Thẻ gộp nhiều giao dịch, ngăn nhau bằng dòng kẻ bắt đầu từ phần chữ.
class TransactionGroup extends StatelessWidget {
  const TransactionGroup({
    required this.transactions,
    required this.onTap,
    this.showDate = true,
    super.key,
  });

  final List<FinanceTransaction> transactions;
  final ValueChanged<String> onTap;
  final bool showDate;

  @override
  Widget build(BuildContext context) => FinanceCard.list(
    child: Column(
      children: [
        for (final (index, item) in transactions.indexed) ...[
          if (index > 0) const Divider(indent: 74, endIndent: 16),
          TransactionTile(
            transaction: item,
            showDate: showDate,
            onTap: () => onTap(item.id),
          ),
        ],
      ],
    ),
  );
}
