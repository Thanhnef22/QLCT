import 'package:flutter/material.dart';

import '../app/app_routes.dart';
import '../app/theme_controller.dart';
import '../auth/auth_error_mapper.dart';
import '../auth/auth_service.dart';
import '../widgets/app_dock.dart';
import '../widgets/app_header.dart';
import '../widgets/finance_card.dart';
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
  late final AuthService _authService = widget.authService ?? AuthService();

  Future<void> _signOut() async {
    if (_signingOut) return;
    setState(() => _signingOut = true);
    try {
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

  @override
  Widget build(BuildContext context) {
    final user = _authService.currentUser;
    final themeController = ThemeControllerScope.of(context);
    final fullName = user?.displayName?.trim().isNotEmpty == true
        ? user!.displayName!.trim()
        : 'Tài khoản';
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
                UserAvatar(name: user?.displayName ?? '', radius: 30),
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
        ],
      ),
      bottomNavigationBar: const AppDock(current: AppTab.settings),
    );
  }
}
