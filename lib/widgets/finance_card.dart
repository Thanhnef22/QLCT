import 'package:flutter/material.dart';

import '../app/app_theme.dart';

/// Thẻ trắng không viền, tách khỏi nền bằng một bóng rất nhạt.
class FinanceCard extends StatelessWidget {
  const FinanceCard({
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.radius = AppRadius.card,
    super.key,
  });

  /// Thẻ chứa danh sách: vùng chạm chạy trọn hàng.
  const FinanceCard.list({required this.child, super.key})
    : padding = const EdgeInsets.symmetric(vertical: 6),
      radius = AppRadius.list;

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: AppPalette.of(context).shadow,
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: borderRadius,
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: double.infinity,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}
