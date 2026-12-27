import 'package:flutter/material.dart';

import '../app/app_theme.dart';

/// Màn trống hoặc lỗi: một biểu tượng, một câu, nhiều nhất một việc để làm.
class MessagePanel extends StatelessWidget {
  const MessagePanel({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        // Phần đáy gồm cả thanh nổi khi Scaffold dùng extendBody.
        padding: EdgeInsets.fromLTRB(
          32,
          24,
          32,
          24 + MediaQuery.paddingOf(context).bottom,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: AppPalette.of(context).well,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Icon(icon, size: 32),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (actionLabel != null) ...[
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: onAction,
                  icon: Icon(actionIcon ?? Icons.add_rounded),
                  label: Text(actionLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

enum StatePanelType { loading, empty, error }

class StatePanel extends StatelessWidget {
  const StatePanel({required this.type, this.onAction, super.key});

  final StatePanelType type;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => switch (type) {
    StatePanelType.loading => const MessagePanel(
      icon: Icons.hourglass_top_rounded,
      title: 'Đang tải dữ liệu',
      message: 'Dữ liệu của bạn sắp sẵn sàng.',
    ),
    StatePanelType.empty => MessagePanel(
      icon: Icons.receipt_long_outlined,
      title: 'Chưa có dữ liệu',
      message: 'Thêm giao dịch đầu tiên để bắt đầu theo dõi.',
      actionLabel: 'Thêm giao dịch',
      onAction: onAction,
    ),
    StatePanelType.error => MessagePanel(
      icon: Icons.cloud_off_rounded,
      title: 'Không thể tải dữ liệu',
      message: 'Kiểm tra kết nối rồi thử lại.',
      actionLabel: 'Thử lại',
      actionIcon: Icons.refresh_rounded,
      onAction: onAction,
    ),
  };
}
