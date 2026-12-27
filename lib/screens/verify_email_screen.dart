import 'package:flutter/material.dart';

import '../app/app_routes.dart';
import '../auth/auth_error_mapper.dart';
import '../auth/auth_service.dart';
import '../widgets/app_header.dart';
import '../widgets/busy_label.dart';
import '../widgets/code_field.dart';

/// Thông tin vừa nhập ở màn hình trước. API cần cả mật khẩu lẫn mã.
typedef PendingAccount = ({String email, String password});

class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen(this.account, {super.key});

  final PendingAccount account;

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function(AuthService auth) action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action(AuthScope.read(context));
    } catch (error) {
      _show(AuthErrorMapper.message(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _show(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _verify() async {
    if (!_formKey.currentState!.validate()) return;
    await _run((auth) async {
      await auth.verifyEmail(
        email: widget.account.email,
        password: widget.account.password,
        code: _code.text,
      );
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, AppRoutes.start, (_) => false);
    });
  }

  Future<void> _resend() => _run((auth) async {
    await auth.resendCode(widget.account.email);
    _show('Đã yêu cầu mã mới. Mỗi lần gửi cách nhau 60 giây.');
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Scaffold(
      appBar: innerAppBar(context, ''),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Xác minh email', style: theme.textTheme.headlineMedium),
                const SizedBox(height: 8),
                Text(
                  'Nhập mã 6 số trong thư gửi tới ${widget.account.email}. '
                  'Mã có hiệu lực trong 10 phút.',
                  style: muted,
                ),
                const SizedBox(height: 28),
                CodeField(controller: _code, onSubmitted: _verify),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _busy ? null : _verify,
                  child: BusyLabel(busy: _busy, label: 'Xác minh'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _busy ? null : _resend,
                  child: const Text('Gửi lại mã'),
                ),
                const SizedBox(height: 12),
                Text(
                  'Không thấy thư? Hãy kiểm tra mục thư rác. Nếu bạn đã có tài '
                  'khoản với email này, hãy quay lại và đăng nhập.',
                  style: muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
