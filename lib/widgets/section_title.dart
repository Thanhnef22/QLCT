import 'package:flutter/material.dart';

/// Tiêu đề mục, thụt thêm 4 để thẳng với góc bo lớn của thẻ.
class SectionTitle extends StatelessWidget {
  const SectionTitle({
    required this.title,
    this.trailing,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String title;

  /// Giá trị phụ bên phải, ví dụ tổng trong ngày.
  final String? trailing;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Padding(
        padding: const EdgeInsets.only(left: 4),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(title, style: theme.textTheme.titleLarge),
              ),
            ),
            if (trailing != null)
              Container(
                constraints: const BoxConstraints(maxWidth: 170),
                padding: const EdgeInsets.only(left: 12, right: 4),
                child: Text(
                  trailing!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ),
            if (actionLabel != null)
              TextButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ),
      ),
    );
  }
}
