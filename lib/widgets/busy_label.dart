import 'package:flutter/material.dart';

/// Nhãn nút gửi biểu mẫu, đổi thành vòng xoay khi đang xử lý.
class BusyLabel extends StatelessWidget {
  const BusyLabel({required this.busy, required this.label, super.key});

  final bool busy;
  final String label;

  @override
  Widget build(BuildContext context) => busy
      ? const SizedBox.square(
          dimension: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        )
      : Text(label);
}
