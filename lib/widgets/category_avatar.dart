import 'package:flutter/material.dart';

import '../finance/finance_visuals.dart';

/// Ô biểu tượng danh mục: nét màu mực trên nền nhạt của chính màu danh mục.
class CategoryAvatar extends StatelessWidget {
  const CategoryAvatar({
    required this.icon,
    required this.color,
    this.size = 46,
    super.key,
  });

  final String icon;
  final String color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: financeColor(color).withAlpha(dark ? 77 : 56),
        borderRadius: BorderRadius.circular(size * .33),
      ),
      child: Icon(
        financeIcon(icon),
        size: size * .48,
        color: theme.colorScheme.onSurface,
      ),
    );
  }
}
