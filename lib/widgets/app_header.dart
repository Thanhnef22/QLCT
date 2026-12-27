import 'package:flutter/material.dart';

/// Nút tròn trắng ở thanh trên.
class CircleButton extends StatelessWidget {
  const CircleButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: 22),
      style: IconButton.styleFrom(
        fixedSize: const Size.square(48),
        backgroundColor: colors.surfaceContainerLow,
        foregroundColor: colors.onSurface,
      ),
    );
  }
}

/// Thanh trên của màn con: nút tròn quay lại, tiêu đề ở giữa.
AppBar innerAppBar(BuildContext context, String title) => AppBar(
  automaticallyImplyLeading: false,
  centerTitle: true,
  leadingWidth: 88,
  leading: Navigator.canPop(context)
      ? Center(
          child: CircleButton(
            icon: Icons.chevron_left_rounded,
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: () => Navigator.maybePop(context),
          ),
        )
      : null,
  title: title.isEmpty ? null : Text(title),
);

/// Thanh trên của một tab: tiêu đề lớn bên trái.
AppBar tabAppBar(BuildContext context, String title, {Widget? action}) =>
    AppBar(
      automaticallyImplyLeading: false,
      centerTitle: false,
      titleSpacing: 20,
      toolbarHeight: 72,
      title: Text(title, style: Theme.of(context).textTheme.headlineMedium),
      actions: [?action, const SizedBox(width: 20)],
    );
