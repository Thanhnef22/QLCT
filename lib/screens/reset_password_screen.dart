import 'package:flutter/material.dart';

import '../auth/auth_error_mapper.dart';
import '../auth/auth_service.dart';
import '../auth/auth_validation.dart';
import '../widgets/app_header.dart';
import '../widgets/busy_label.dart';
import '../widgets/code_field.dart';
import '../widgets/password_field.dart';

/// Hai bước trên một màn hình: xin mã qua email, rồi nhập mã và mật khẩu mới.
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  bool _codeSent = false;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final auth = AuthScope.read(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (!_codeSent) {
        await auth.sendPasswordReset(_email.text.trim());
        if (mounted) setState(() => _codeSent = true);
        return;
      }
      await auth.resetPassword(
        email: _email.text.trim(),
        code: _code.text,
        password: _password.text,
      );
      if (!mounted) return;
      Navigator.pop(context);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Đã đổi mật khẩu. Hãy đăng nhập bằng mật khẩu mới.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(AuthErrorMapper.message(error))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
                Text('Đặt lại mật khẩu', style: theme.textTheme.headlineMedium),
                const SizedBox(height: 8),
                Text(
                  _codeSent
                      ? 'Nếu ${_email.text.trim()} có tài khoản, mã 6 số đã được '
                            'gửi tới đó. Mọi thiết bị sẽ phải đăng nhập lại.'
                      : 'Nhập email của bạn để nhận mã đặt lại mật khẩu.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 28),
                if (!_codeSent)
                  TextFormField(
                    controller: _email,
                    validator: AuthValidation.email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    onFieldSubmitted: (_) => _submit(),
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      hintText: 'name@example.com',
                      prefixIcon: Icon(Icons.mail_outline_rounded),
                    ),
                  )
                else ...[
                  CodeField(controller: _code),
                  const SizedBox(height: 16),
                  PasswordField(
                    controller: _password,
                    validator: AuthValidation.registrationPassword,
                    label: 'Mật khẩu mới',
                    helperText: 'Tối thiểu 8 ký tự',
                    autofillHint: AutofillHints.newPassword,
                    onSubmitted: _submit,
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: BusyLabel(
                    busy: _busy,
                    label: _codeSent ? 'Đổi mật khẩu' : 'Gửi mã',
                  ),
                ),
                if (_codeSent)
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                            _codeSent = false;
                            _code.clear();
                          }),
                    child: const Text('Đổi email hoặc gửi lại mã'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
