import 'package:flutter/material.dart';

/// Đường răng cưa của tấm vé: chấm mảnh và hai khuyết tròn cùng màu nền.
class TicketDivider extends StatelessWidget {
  const TicketDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return CustomPaint(
      size: const Size(double.infinity, 22),
      painter: _TicketPainter(
        notch: colors.surface,
        dots: colors.outlineVariant,
      ),
    );
  }
}

class _TicketPainter extends CustomPainter {
  _TicketPainter({required this.notch, required this.dots});

  final Color notch;
  final Color dots;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.height / 2;
    final dot = Paint()..color = dots;
    for (var x = 20.0; x <= size.width - 20; x += 8) {
      canvas.drawCircle(Offset(x, middle), 1.5, dot);
    }
    final hole = Paint()..color = notch;
    canvas
      ..drawCircle(Offset(0, middle), 11, hole)
      ..drawCircle(Offset(size.width, middle), 11, hole);
  }

  @override
  bool shouldRepaint(_TicketPainter oldDelegate) =>
      oldDelegate.notch != notch || oldDelegate.dots != dots;
}
