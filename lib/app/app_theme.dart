import 'package:flutter/material.dart';

import '../finance/finance_rules.dart';

// Bảng màu và kích thước theo DESIGN.md (Even Keel).

const tabularFigures = [FontFeature.tabularFigures()];

abstract final class AppRadius {
  static const tile = 15.0;
  static const field = 18.0;
  static const list = 28.0;
  static const card = 30.0;
  static const hero = 34.0;
}

/// Màu mang nghĩa tài chính mà [ColorScheme] không có sẵn.
///
/// `income`/`expense`/`warning` dùng cho chữ; bản `Fill` dùng cho thanh và khối.
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.income,
    required this.incomeFill,
    required this.incomeWash,
    required this.expense,
    required this.expenseFill,
    required this.expenseWash,
    required this.warning,
    required this.warningFill,
    required this.well,
    required this.ink,
    required this.onInk,
    required this.actionWash,
    required this.hero,
    required this.shadow,
  });

  final Color income;
  final Color incomeFill;
  final Color incomeWash;
  final Color expense;
  final Color expenseFill;
  final Color expenseWash;
  final Color warning;
  final Color warningFill;

  /// Rãnh của thanh tỷ lệ và bộ chọn.
  final Color well;

  /// Nút chính màu mực ở các màn con.
  final Color ink;
  final Color onInk;

  /// Nền nhạt của nút phụ.
  final Color actionWash;

  /// Thẻ cân bằng ở Trang chủ, tối ở cả hai chế độ.
  final Color hero;
  final Color shadow;

  // Màu trên thẻ cân bằng, giống nhau ở cả hai chế độ.
  static const heroGlow = Color(0xFF5B4BFF);
  static const heroMuted = Color(0xFFB9B6CC);
  static const heroIncome = Color(0xFF4BE3A4);
  static const heroExpense = Color(0xFFFF8B7A);

  static const light = AppPalette(
    income: Color(0xFF0A7A4B),
    incomeFill: Color(0xFF0FA968),
    incomeWash: Color(0xFFDDF5EA),
    expense: Color(0xFFC23A28),
    expenseFill: Color(0xFFF0503C),
    expenseWash: Color(0xFFFDE6E1),
    warning: Color(0xFF8A5800),
    warningFill: Color(0xFFFFBE2E),
    well: Color(0xFFECE9E1),
    ink: Color(0xFF17152B),
    onInk: Color(0xFFFFFFFF),
    actionWash: Color(0xFFECEAFF),
    hero: Color(0xFF17152B),
    shadow: Color(0x0F17152B),
  );

  static const dark = AppPalette(
    income: Color(0xFF4BE3A4),
    incomeFill: Color(0xFF4BE3A4),
    incomeWash: Color(0xFF15372B),
    expense: Color(0xFFFF8B7A),
    expenseFill: Color(0xFFFF8B7A),
    expenseWash: Color(0xFF3F1F1B),
    warning: Color(0xFFFFBE2E),
    warningFill: Color(0xFFFFBE2E),
    well: Color(0xFF2E2B47),
    ink: Color(0xFFF4F2FA),
    onInk: Color(0xFF17152B),
    actionWash: Color(0xFF2A2658),
    hero: Color(0xFF201D3A),
    shadow: Color(0x00000000),
  );

  static AppPalette of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppPalette>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  Color budgetText(BudgetStatus status) => switch (status) {
    BudgetStatus.safe => income,
    BudgetStatus.warning => warning,
    BudgetStatus.exceeded => expense,
  };

  Color budgetFill(BudgetStatus status) => switch (status) {
    BudgetStatus.safe => incomeFill,
    BudgetStatus.warning => warningFill,
    BudgetStatus.exceeded => expenseFill,
  };

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(AppPalette? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      income: mix(income, other.income),
      incomeFill: mix(incomeFill, other.incomeFill),
      incomeWash: mix(incomeWash, other.incomeWash),
      expense: mix(expense, other.expense),
      expenseFill: mix(expenseFill, other.expenseFill),
      expenseWash: mix(expenseWash, other.expenseWash),
      warning: mix(warning, other.warning),
      warningFill: mix(warningFill, other.warningFill),
      well: mix(well, other.well),
      ink: mix(ink, other.ink),
      onInk: mix(onInk, other.onInk),
      actionWash: mix(actionWash, other.actionWash),
      hero: mix(hero, other.hero),
      shadow: mix(shadow, other.shadow),
    );
  }
}

abstract final class AppTheme {
  static const _body = 'Inter';

  /// Font tròn cho con số, tiêu đề và nút.
  static const _rounded = 'Nunito';

  /// Nền nút hành động, giữ nguyên ở hai chế độ để chữ trắng luôn đọc được.
  static const _action = Color(0xFF5B4BFF);

  static const _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: _action,
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFECEAFF),
    onPrimaryContainer: Color(0xFF3D2FD1),
    secondary: Color(0xFF17152B),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFECE9E1),
    onSecondaryContainer: Color(0xFF17152B),
    tertiary: Color(0xFF8A5800),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFFFFF0CC),
    onTertiaryContainer: Color(0xFF573800),
    error: Color(0xFFC23A28),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFFDE6E1),
    onErrorContainer: Color(0xFF7C1E12),
    surface: Color(0xFFF5F3EE),
    onSurface: Color(0xFF17152B),
    onSurfaceVariant: Color(0xFF63606F),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFFFFFFF),
    surfaceContainer: Color(0xFFFFFFFF),
    surfaceContainerHigh: Color(0xFFFFFFFF),
    surfaceContainerHighest: Color(0xFFECE9E1),
    outline: Color(0xFF8B8798),
    outlineVariant: Color(0xFFE4E0D6),
    inverseSurface: Color(0xFF17152B),
    onInverseSurface: Color(0xFFF4F2FA),
    inversePrimary: Color(0xFFB3AAFF),
  );

  static const _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF9A8FFF),
    onPrimary: Color(0xFF17152B),
    primaryContainer: Color(0xFF2A2658),
    onPrimaryContainer: Color(0xFFD5D0FF),
    secondary: Color(0xFFF4F2FA),
    onSecondary: Color(0xFF17152B),
    secondaryContainer: Color(0xFF2E2B47),
    onSecondaryContainer: Color(0xFFF4F2FA),
    tertiary: Color(0xFFFFBE2E),
    onTertiary: Color(0xFF3A2600),
    tertiaryContainer: Color(0xFF43340F),
    onTertiaryContainer: Color(0xFFFFE3A3),
    error: Color(0xFFFF8B7A),
    onError: Color(0xFF3F0F08),
    errorContainer: Color(0xFF3F1F1B),
    onErrorContainer: Color(0xFFFFD6CF),
    surface: Color(0xFF100F1C),
    onSurface: Color(0xFFF4F2FA),
    onSurfaceVariant: Color(0xFFA5A2B8),
    surfaceContainerLowest: Color(0xFF0B0A14),
    surfaceContainerLow: Color(0xFF1C1A30),
    surfaceContainer: Color(0xFF1C1A30),
    surfaceContainerHigh: Color(0xFF242139),
    surfaceContainerHighest: Color(0xFF2E2B47),
    outline: Color(0xFF858199),
    outlineVariant: Color(0xFF322F4A),
    inverseSurface: Color(0xFFF4F2FA),
    onInverseSurface: Color(0xFF17152B),
    inversePrimary: _action,
  );

  static ThemeData get light => _build(_lightScheme, AppPalette.light);
  static ThemeData get dark => _build(_darkScheme, AppPalette.dark);

  static ThemeData _build(ColorScheme scheme, AppPalette palette) {
    final text = _textTheme(scheme);
    final card = scheme.surfaceContainerLow;

    OutlineInputBorder inputBorder(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          borderSide: BorderSide(color: color, width: width),
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      extensions: [palette],
      scaffoldBackgroundColor: scheme.surface,
      fontFamily: _body,
      textTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 64,
        titleTextStyle: text.titleSmall,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: card,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 18,
        ),
        border: inputBorder(scheme.outlineVariant),
        enabledBorder: inputBorder(scheme.outlineVariant),
        focusedBorder: inputBorder(scheme.primary, 2),
        errorBorder: inputBorder(scheme.error),
        focusedErrorBorder: inputBorder(scheme.error, 2),
        labelStyle: TextStyle(color: scheme.onSurfaceVariant),
        hintStyle: TextStyle(color: scheme.onSurfaceVariant),
        prefixIconColor: scheme.onSurfaceVariant,
        suffixIconColor: scheme.onSurfaceVariant,
        errorMaxLines: 2,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 56),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          shape: const StadiumBorder(),
          backgroundColor: _action,
          foregroundColor: Colors.white,
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 56),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: const StadiumBorder(),
          side: BorderSide(color: scheme.outlineVariant),
          foregroundColor: scheme.onSurface,
          backgroundColor: card,
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: const StadiumBorder(),
          textStyle: text.labelLarge,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: card,
        selectedColor: palette.ink,
        side: BorderSide(color: scheme.outlineVariant),
        shape: const StadiumBorder(),
        showCheckmark: false,
        labelStyle: text.labelMedium,
        secondaryLabelStyle: text.labelMedium?.copyWith(color: palette.onInk),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: _action,
        foregroundColor: Colors.white,
        elevation: 0,
        highlightElevation: 0,
        shape: const StadiumBorder(),
        extendedTextStyle: text.labelLarge,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurface,
        titleTextStyle: text.titleMedium,
        subtitleTextStyle: text.bodySmall,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyMedium,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.hero),
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
        ),
        textStyle: text.bodyMedium,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: text.bodyMedium?.copyWith(
          color: scheme.onInverseSurface,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
        ),
      ),
    );
  }

  static TextTheme _textTheme(ColorScheme scheme) {
    // Ghi rõ font: nút, tiêu đề... lấy kiểu chữ trực tiếp từ đây nên không
    // được ThemeData.fontFamily bổ sung.
    TextStyle style(
      String family,
      double size,
      FontWeight weight, {
      double height = 1.35,
      double spacing = 0,
      Color? color,
    }) => TextStyle(
      fontFamily: family,
      fontSize: size,
      fontWeight: weight,
      height: height,
      letterSpacing: spacing,
      color: color ?? scheme.onSurface,
      fontFeatures: tabularFigures,
    );

    const bold = FontWeight.w800;
    return TextTheme(
      // Số chính của màn.
      displaySmall: style(_rounded, 50, bold, height: 1.1, spacing: -1.2),
      // Số chính trong thẻ.
      headlineLarge: style(_rounded, 38, bold, height: 1.15, spacing: -.8),
      // Lời chào, tiêu đề tab.
      headlineMedium: style(_rounded, 30, bold, height: 1.2, spacing: -.5),
      titleLarge: style(_rounded, 20, bold, height: 1.25),
      titleMedium: style(_body, 16, FontWeight.w600, height: 1.3),
      // Tiêu đề thanh trên của màn con.
      titleSmall: style(_rounded, 18, bold, height: 1.25),
      bodyLarge: style(_body, 16, FontWeight.w400, height: 1.45),
      bodyMedium: style(_body, 15, FontWeight.w400, height: 1.4),
      bodySmall: style(
        _body,
        13,
        FontWeight.w400,
        color: scheme.onSurfaceVariant,
      ),
      // Nút và số tiền trong danh sách.
      labelLarge: style(_rounded, 16, FontWeight.w700),
      labelMedium: style(_body, 13, FontWeight.w600),
      labelSmall: style(_body, 11, FontWeight.w600, height: 1.2),
    );
  }
}
