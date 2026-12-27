import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../auth/auth_validation.dart';

/// Ô nhập mã 6 số gửi qua email.
class CodeField extends StatelessWidget {
  const CodeField({required this.controller, this.onSubmitted, super.key});

  final TextEditingController controller;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    validator: AuthValidation.code,
    keyboardType: TextInputType.number,
    autofillHints: const [AutofillHints.oneTimeCode],
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(6),
    ],
    onFieldSubmitted: (_) => onSubmitted?.call(),
    decoration: const InputDecoration(
      labelText: 'Mã xác nhận',
      hintText: '6 chữ số',
      prefixIcon: Icon(Icons.pin_outlined),
    ),
  );
}
