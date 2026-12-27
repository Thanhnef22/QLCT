import 'package:flutter/material.dart';

import '../app/app_theme.dart';

/// Bộ chọn dạng rãnh: mục đang chọn là một viên trắng nổi lên.
class SegmentedPill<T> extends StatelessWidget {
  const SegmentedPill({
    required this.options,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final Map<T, String> options;
  final T selected;

  /// `null` khi biểu mẫu đang gửi.
  final ValueChanged<T>? onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final palette = AppPalette.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Material(
      color: palette.well,
      shape: const StadiumBorder(),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            for (final MapEntry(key: value, value: label) in options.entries)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: value == selected,
                  child: Material(
                    color: value == selected
                        ? (dark
                              ? colors.surfaceContainerLow
                              : colors.surfaceContainerLowest)
                        : Colors.transparent,
                    elevation: value == selected && !dark ? 1 : 0,
                    shadowColor: palette.shadow,
                    shape: const StadiumBorder(),
                    child: InkWell(
                      customBorder: const StadiumBorder(),
                      onTap: onSelected == null
                          ? null
                          : () => onSelected!(value),
                      child: Container(
                        height: 44,
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            label,
                            maxLines: 1,
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontSize: 15,
                              color: value == selected
                                  ? colors.onSurface
                                  : colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
