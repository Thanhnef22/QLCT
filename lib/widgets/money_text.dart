import 'package:flutter/material.dart';

import '../finance/finance_format.dart';

/// Số tiền lớn: con số đọc trước, ký hiệu ₫ nhỏ và mờ hơn. Tự thu nhỏ khi dài.
class MoneyText extends StatelessWidget {
  const MoneyText(
    this.amount, {
    required this.style,
    this.sign = '',
    this.alignment = Alignment.centerLeft,
    super.key,
  });

  final int amount;
  final TextStyle? style;
  final String sign;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final base = style ?? DefaultTextStyle.of(context).style;
    final text = '$sign${formatVnd(amount)}';
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: Text.rich(
        TextSpan(
          text: text.substring(0, text.length - 2),
          children: [
            TextSpan(
              text: ' ₫',
              style: TextStyle(
                fontSize: (base.fontSize ?? 16) * .56,
                color: base.color?.withValues(alpha: .6),
              ),
            ),
          ],
        ),
        style: base,
        maxLines: 1,
      ),
    );
  }
}
