import 'package:flutter/material.dart';

import '../app/app_routes.dart';
import '../app/app_theme.dart';

enum AppTab {
  home('Trang chủ', Icons.home_rounded, AppRoutes.home),
  transactions('Giao dịch', Icons.receipt_long_rounded, AppRoutes.transactions),
  reports('Báo cáo', Icons.bar_chart_rounded, AppRoutes.reports),
  settings('Cài đặt', Icons.settings_rounded, AppRoutes.settings);

  const AppTab(this.label, this.icon, this.route);

  final String label;
  final IconData icon;
  final String route;

  void open(BuildContext context) =>
      Navigator.pushReplacementNamed(context, route);
}

/// Mở biểu mẫu thêm giao dịch và báo khi đã lưu.
Future<void> openAddTransaction(BuildContext context) async {
  final saved = await Navigator.pushNamed(context, AppRoutes.addTransaction);
  if (saved == true && context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Đã lưu giao dịch.')));
  }
}

/// Khoảng trống cuối danh sách để hàng cuối không nằm dưới thanh nổi.
const dockClearance = 130.0;

/// Thanh nổi: viên chứa bốn tab và nút tròn thêm giao dịch.
class AppDock extends StatelessWidget {
  const AppDock({required this.current, super.key});

  final AppTab current;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, .45],
          colors: [colors.surface.withAlpha(0), colors.surface],
        ),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
          child: Row(
            children: [
              Expanded(
                child: Material(
                  color: colors.surfaceContainerLow,
                  elevation: 6,
                  shadowColor: AppPalette.of(context).shadow,
                  shape: const StadiumBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: SizedBox(
                    height: 64,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Row(
                        children: [
                          for (final tab in AppTab.values)
                            Expanded(
                              child: _DockItem(
                                tab: tab,
                                selected: tab == current,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox.square(
                dimension: 64,
                child: FloatingActionButton(
                  heroTag: null,
                  tooltip: 'Thêm giao dịch',
                  onPressed: () => openAddTransaction(context),
                  child: const Icon(Icons.add_rounded, size: 30),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DockItem extends StatelessWidget {
  const _DockItem({required this.tab, required this.selected});

  final AppTab tab;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = selected
        ? theme.colorScheme.onSurface
        : theme.colorScheme.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: selected ? null : () => tab.open(context),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              tab.icon,
              size: 24,
              color: selected ? color : theme.colorScheme.outline,
            ),
            const SizedBox(height: 3),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  tab.label,
                  maxLines: 1,
                  style: theme.textTheme.labelSmall?.copyWith(color: color),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Nút viên màu mực ở đáy màn con.
class DockButton extends StatelessWidget {
  const DockButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return SizedBox(
      width: MediaQuery.sizeOf(context).width - 40,
      height: 56,
      child: FloatingActionButton.extended(
        heroTag: null,
        backgroundColor: palette.ink,
        foregroundColor: palette.onInk,
        onPressed: onPressed,
        icon: Icon(icon),
        label: Text(label),
      ),
    );
  }
}
