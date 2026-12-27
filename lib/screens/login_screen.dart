import 'dart:async';

import 'package:flutter/material.dart';

import '../app/app_routes.dart';
import '../auth/auth_error_mapper.dart';
import '../auth/auth_service.dart';
import '../auth/auth_validation.dart';
import '../widgets/balance_hero.dart';
import '../data/api_client.dart';
import '../widgets/busy_label.dart';
import '../widgets/password_field.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (!_formKey.currentState!.validate() || _busy) return;
    setState(() => _busy = true);
    final auth = AuthScope.read(context);
    final account = (email: _email.text.trim(), password: _password.text);
    try {
      await auth.signIn(email: account.email, password: account.password);
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, AppRoutes.start, (_) => false);
    } catch (error) {
      if (!mounted) return;
      if (error is ApiException && error.code == 'email_not_verified') {
        // Mã cũ có thể đã hết hạn. Máy chủ tự bỏ qua nếu vừa gửi.
        unawaited(auth.resendCode(account.email).catchError((_) {}));
        unawaited(
          Navigator.pushNamed(
            context,
            AppRoutes.verifyEmail,
            arguments: account,
          ),
        );
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AuthErrorMapper.message(error))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Align(alignment: Alignment.centerLeft, child: TiltMark()),
                const SizedBox(height: 24),
                Text(
                  'Chào mừng trở lại',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  'Đăng nhập để tiếp tục quản lý tài chính của bạn.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 32),
                TextFormField(
                  controller: _email,
                  validator: AuthValidation.email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    hintText: 'name@example.com',
                    prefixIcon: Icon(Icons.mail_outline_rounded),
                  ),
                ),
                const SizedBox(height: 16),
                PasswordField(
                  controller: _password,
                  validator: AuthValidation.loginPassword,
                  onSubmitted: _signIn,
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _busy
                        ? null
                        : () => Navigator.pushNamed(
                            context,
                            AppRoutes.resetPassword,
                          ),
                    child: const Text('Quên mật khẩu?'),
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: _busy ? null : _signIn,
                  child: BusyLabel(busy: _busy, label: 'Đăng nhập'),
                ),
                const SizedBox(height: 28),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text('Chưa có tài khoản? '),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => Navigator.pushNamed(
                              context,
                              AppRoutes.register,
                            ),
                      child: const Text('Đăng ký'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
