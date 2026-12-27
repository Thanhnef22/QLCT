import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/app_theme.dart';
import '../finance/finance_format.dart';
import 'money_text.dart';

/// Thẻ mực duy nhất của app: số dư và chiếc cân nghiêng về phía nặng hơn
/// giữa thu và chi trong tháng.
class BalanceHero extends StatelessWidget {
  const BalanceHero({
    required this.balance,
    required this.income,
    required this.expense,
    super.key,
  });

  final int balance;
  final int income;
  final int expense;

  /// -1 khi chỉ có chi, 1 khi chỉ có thu, 0 khi bằng nhau.
  static double tiltOf(int income, int expense) {
    final heavier = math.max(income, expense);
    return heavier == 0 ? 0 : (income - expense) / heavier;
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final tilt = tiltOf(income, expense);
    final (status, statusColor) = tilt > 0
        ? ('Tháng này dư', AppPalette.heroIncome)
        : tilt < 0
        ? ('Tháng này hụt', AppPalette.heroExpense)
        : ('Cân bằng', AppPalette.heroMuted);
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppPalette.of(context).hero,
        borderRadius: BorderRadius.circular(AppRadius.hero),
        gradient: RadialGradient(
          center: const Alignment(1.05, -1.1),
          radius: 1.25,
          colors: [
            Color.alphaBlend(
              AppPalette.heroGlow.withAlpha(140),
              AppPalette.of(context).hero,
            ),
            AppPalette.of(context).hero,
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Số dư hiện tại',
                  style: text.bodyMedium?.copyWith(color: AppPalette.heroMuted),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                constraints: const BoxConstraints(maxWidth: 140),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: ShapeDecoration(
                  color: statusColor.withAlpha(38),
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  status,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.labelMedium?.copyWith(color: statusColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          MoneyText(
            balance,
            style: text.displaySmall?.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 10),
          ExcludeSemantics(child: _TiltBeam(tilt: tilt)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _HeroStat(
                  label: 'Chi tiêu tháng này',
                  amount: expense,
                  color: AppPalette.heroExpense,
                  end: false,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _HeroStat(
                  label: 'Thu nhập tháng này',
                  amount: income,
                  color: AppPalette.heroIncome,
                  end: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({
    required this.label,
    required this.amount,
    required this.color,
    required this.end,
  });

  final String label;
  final int amount;
  final Color color;
  final bool end;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: end
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: text.bodySmall?.copyWith(color: AppPalette.heroMuted),
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            formatVnd(amount),
            style: text.labelLarge?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

class _TiltBeam extends StatelessWidget {
  const _TiltBeam({required this.tilt});

  final double tilt;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: tilt),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 700),
    curve: Curves.easeOutBack,
    builder: (context, value, _) => CustomPaint(
      size: const Size(double.infinity, 72),
      painter: TiltPainter(tilt: value),
    ),
  );
}

/// Đòn cân: quả san hô là chi, quả bạc hà là thu; bên nặng hơn thì to và thấp.
class TiltPainter extends CustomPainter {
  const TiltPainter({required this.tilt, this.scale = 1});

  static const _maxAngle = 4.5 * math.pi / 180;

  final double tilt;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final pivot = Offset(size.width / 2, size.height - 16 * scale);
    final half = size.width / 2;
    final beam = 5 * scale;

    canvas.drawPath(
      Path()
        ..moveTo(pivot.dx, pivot.dy + beam / 2 + 1)
        ..lineTo(pivot.dx - 10 * scale, pivot.dy + 16 * scale)
        ..lineTo(pivot.dx + 10 * scale, pivot.dy + 16 * scale)
        ..close(),
      Paint()..color = Colors.white.withAlpha(140),
    );

    canvas
      ..save()
      ..translate(pivot.dx, pivot.dy)
      ..rotate(tilt * _maxAngle);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: half * 2, height: beam),
        Radius.circular(beam),
      ),
      Paint()..color = Colors.white.withAlpha(72),
    );
    void weight(double side, double share, Color color) {
      final radius = (10 + 10 * share.clamp(0.0, 1.0)) * scale;
      canvas.drawCircle(
        Offset(side * (half - 26 * scale), -radius - beam / 2),
        radius,
        Paint()..color = color,
      );
    }

    weight(-1, (1 - tilt) / 2, AppPalette.heroExpense);
    weight(1, (1 + tilt) / 2, AppPalette.heroIncome);
    canvas.restore();
  }

  @override
  bool shouldRepaint(TiltPainter oldDelegate) =>
      oldDelegate.tilt != tilt || oldDelegate.scale != scale;
}

/// Biểu tượng app ở màn đăng nhập: chiếc cân thu nhỏ.
class TiltMark extends StatelessWidget {
  const TiltMark({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 72,
    height: 72,
    padding: const EdgeInsets.fromLTRB(10, 10, 10, 14),
    decoration: BoxDecoration(
      color: AppPalette.of(context).hero,
      borderRadius: BorderRadius.circular(22),
    ),
    child: const CustomPaint(painter: TiltPainter(tilt: 1, scale: .52)),
  );
}
