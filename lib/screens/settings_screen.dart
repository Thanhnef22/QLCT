import 'package:flutter/material.dart';

import '../app/app_routes.dart';
import '../app/theme_controller.dart';
import '../auth/auth_error_mapper.dart';
import '../auth/auth_service.dart';
import '../auth/auth_validation.dart';
import '../widgets/app_dock.dart';
import '../widgets/app_header.dart';
import '../widgets/busy_label.dart';
import '../widgets/finance_card.dart';
import '../widgets/password_field.dart';
import '../widgets/section_title.dart';
import '../widgets/user_avatar.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({this.authService, super.key});

  final AuthService? authService;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _signingOut = false;
  late final AuthService _authService =
      widget.authService ?? AuthScope.read(context);

  Future<void> _signOut() async {
    if (_signingOut) return;
    setState(() => _signingOut = true);
    try {
      final pending = await _authService.pendingCount();
      if (!mounted) return;
      if (pending > 0 && !await _confirmLoss(pending)) return;
      await _authService.signOut();
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, AppRoutes.start, (_) => false);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AuthErrorMapper.message(error))));
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  Future<bool> _confirmLoss(int pending) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Còn thay đổi chưa đồng bộ'),
          content: Text(
            '$pending thay đổi chưa gửi lên máy chủ và sẽ mất nếu bạn đăng '
            'xuất bây giờ. Hãy kết nối mạng và đợi đồng bộ xong.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Vẫn đăng xuất'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Ở lại'),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _deleteAccount() async {
    final deleted = await showDialog<bool>(
      context: context,
      builder: (_) => _DeleteAccountDialog(_authService),
    );
    if (deleted != true || !mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, AppRoutes.start, (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final user = _authService.currentUser;
    final themeController = ThemeControllerScope.of(context);
    final fullName = user?.fullName ?? 'Tài khoản';
    final theme = Theme.of(context);
    return Scaffold(
      extendBody: true,
      appBar: tabAppBar(context, 'Cài đặt'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, dockClearance),
        children: [
          FinanceCard(
            child: Row(
              children: [
                UserAvatar(name: user?.fullName ?? '', radius: 30),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(fullName, style: theme.textTheme.titleLarge),
                      const SizedBox(height: 2),
                      Text(user?.email ?? '', style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const SectionTitle(title: 'Tùy chỉnh'),
          const SizedBox(height: 4),
          FinanceCard.list(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.category_outlined),
                  title: const Text('Danh mục'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () =>
                      Navigator.pushNamed(context, AppRoutes.categories),
                ),
                const Divider(indent: 56, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.savings_outlined),
                  title: const Text('Ngân sách'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.pushNamed(context, AppRoutes.budgets),
                ),
                const Divider(indent: 56, endIndent: 16),
                SwitchListTile(
                  secondary: const Icon(Icons.dark_mode_outlined),
                  title: const Text('Chế độ tối'),
                  value: themeController.isDark,
                  onChanged: themeController.setDark,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: theme.colorScheme.error,
            ),
            onPressed: _signingOut ? null : _signOut,
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Đăng xuất'),
          ),
          const SizedBox(height: 8),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: theme.colorScheme.error,
            ),
            onPressed: _signingOut ? null : _deleteAccount,
            child: const Text('Xóa tài khoản'),
          ),
        ],
      ),
      bottomNavigationBar: const AppDock(current: AppTab.settings),
    );
  }
}

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog(this.auth);

  final AuthService auth;

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.auth.deleteAccount(_password.text);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = AuthErrorMapper.message(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      scrollable: true,
      title: const Text('Xóa tài khoản?'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Tài khoản cùng toàn bộ giao dịch, danh mục và ngân sách sẽ bị xóa '
              'vĩnh viễn trên mọi thiết bị. Không thể khôi phục.',
            ),
            const SizedBox(height: 16),
            PasswordField(
              controller: _password,
              validator: AuthValidation.loginPassword,
              onSubmitted: _delete,
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: const Text('Hủy'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: theme.colorScheme.error,
            foregroundColor: theme.colorScheme.onError,
          ),
          onPressed: _busy ? null : _delete,
          child: BusyLabel(busy: _busy, label: 'Xóa vĩnh viễn'),
        ),
      ],
    );
  }
}
