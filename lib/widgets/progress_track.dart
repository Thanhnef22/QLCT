import 'package:flutter/material.dart';

import '../app/app_theme.dart';

/// Thanh tỷ lệ bo tròn, dùng cho ngân sách và so sánh.
class ProgressTrack extends StatelessWidget {
  const ProgressTrack({required this.value, required this.color, super.key});

  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(6),
    child: LinearProgressIndicator(
      value: value.clamp(0.0, 1.0),
      minHeight: 10,
      backgroundColor: AppPalette.of(context).well,
      color: color,
    ),
  );
}
