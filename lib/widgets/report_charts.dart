import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../finance/finance_format.dart';
import '../finance/finance_statistics.dart';
import '../finance/finance_visuals.dart';

/// Một thanh ghép theo màu danh mục, thứ tự trùng với danh sách bên dưới.
class CategoryBar extends StatelessWidget {
  const CategoryBar({required this.categories, required this.total, super.key});

  final List<CategoryExpense> categories;
  final int total;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Phân bổ chi tiêu theo danh mục',
    child: SizedBox(
      width: double.infinity,
      height: 18,
      child: CustomPaint(
        painter: _CategoryBarPainter(categories: categories, total: total),
      ),
    ),
  );
}

class _CategoryBarPainter extends CustomPainter {
  _CategoryBarPainter({required this.categories, required this.total});

  static const _gap = 4.0;
  static const _minimum = 6.0;

  final List<CategoryExpense> categories;
  final int total;

  @override
  void paint(Canvas canvas, Size size) {
    if (total <= 0) return;
    // Khoản rất nhỏ vẫn có một chấm; phần còn lại chia theo tỷ lệ.
    final free = size.width - (_gap + _minimum) * categories.length + _gap;
    if (free <= 0) return;
    var left = 0.0;
    for (final category in categories) {
      final width = _minimum + free * category.amount / total;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, 0, width, size.height),
          Radius.circular(math.min(width, size.height) / 2),
        ),
        Paint()..color = financeColor(category.color),
      );
      left += width + _gap;
    }
  }

  @override
  bool shouldRepaint(_CategoryBarPainter oldDelegate) =>
      oldDelegate.categories != categories || oldDelegate.total != total;
}

/// Mỗi cột là một ngày (hoặc một tháng), cột hiện tại được tô màu nhấn.
class ReportTrendChart extends StatelessWidget {
  const ReportTrendChart({
    required this.points,
    required this.now,
    super.key,
  });

  final List<TrendPoint> points;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label:
          'Biểu đồ xu hướng chi tiêu theo thời gian. ${points.map((point) => '${formatDate(point.start)}: ${formatVnd(point.expense)}').join('; ')}',
      child: SizedBox(
        width: double.infinity,
        height: 132,
        child: CustomPaint(
          painter: _TrendPainter(
            points: points,
            current: points.lastIndexWhere(
              (point) => !point.start.isAfter(now),
            ),
            currentColor: colors.primary,
            barColor: Color.lerp(
              colors.onSurface,
              colors.surfaceContainerLow,
              .72,
            )!,
            baseline: colors.outlineVariant,
          ),
        ),
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({
    required this.points,
    required this.current,
    required this.currentColor,
    required this.barColor,
    required this.baseline,
  });

  final List<TrendPoint> points;
  final int current;
  final Color currentColor;
  final Color barColor;
  final Color baseline;

  @override
  void paint(Canvas canvas, Size size) {
    final base = size.height - 1;
    canvas.drawLine(
      Offset(0, base),
      Offset(size.width, base),
      Paint()..color = baseline,
    );
    if (points.isEmpty) return;
    final peak = points.map((point) => point.expense).reduce(math.max);
    if (peak <= 0) return;
    final slot = size.width / points.length;
    final width = math.min(slot * .62, 28.0);
    for (final (index, point) in points.indexed) {
      if (point.expense <= 0) continue;
      final height = math.max(point.expense / peak * (base - 4), 3.0);
      final left = slot * index + (slot - width) / 2;
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(left, base - height, width, height),
          topLeft: Radius.circular(math.min(width / 2, 12)),
          topRight: Radius.circular(math.min(width / 2, 12)),
        ),
        Paint()..color = index == current ? currentColor : barColor,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TrendPainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.current != current ||
      oldDelegate.currentColor != currentColor ||
      oldDelegate.barColor != barColor ||
      oldDelegate.baseline != baseline;
}
