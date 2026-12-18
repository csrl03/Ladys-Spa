import 'package:flutter/material.dart';

/// Design tokens from `docs/DESIGN_SYSTEM.md` — "Soft bloom, neon soul".
class AppColors {
  const AppColors._();

  static const Color ink = Color(0xFF2A1720);
  static const Color inkSoft = Color(0xFF5D4852);
  static const Color muted = Color(0xFF907B84);
  static const Color cream = Color(0xFFFFFAF8);
  static const Color blush = Color(0xFFFBEEF1);
  static const Color rose = Color(0xFFF5D5DE);
  static const Color petal = Color(0xFFEE9AB4);
  static const Color primary = Color(0xFFC92A63);
  static const Color primaryDark = Color(0xFF9C1C4A);
  static const Color primarySoft = Color(0xFFF9DFE7);
  static const Color gold = Color(0xFFD8A35B);
  static const Color night = Color(0xFF08040E);
  static const Color night2 = Color(0xFF140A1E);
  static const Color neonPink = Color(0xFFFF3EA5);
  static const Color neonCyan = Color(0xFF3FE0FF);
  static const Color neonViolet = Color(0xFF9A6BFF);
  static const Color success = Color(0xFF2F8F6B);
  static const Color danger = Color(0xFFC63A4A);
  static const Color white = Color(0xFFFFFFFF);
  static const Color warning = Color(0xFFB7791F);
}

Color hexColor(String hex, {Color fallback = AppColors.primary}) {
  var h = hex.trim().replaceFirst('#', '');
  if (h.length == 6) h = 'FF$h';
  if (h.length != 8) return fallback;
  final value = int.tryParse(h, radix: 16);
  return value == null ? fallback : Color(value);
}

/// Typography helpers. Both bundled fonts are variable fonts, so weights are
/// applied via `fontVariations` (and `fontWeight` as a fallback hint).
class AppType {
  const AppType._();

  static TextStyle manrope({
    double size = 15,
    FontWeight weight = FontWeight.w400,
    double height = 1.6,
    double letterSpacing = 0,
    Color color = AppColors.ink,
    FontStyle style = FontStyle.normal,
    TextDecoration? decoration,
    Color? decorationColor,
    double? wordSpacing,
  }) =>
      TextStyle(
        fontFamily: 'Manrope',
        fontSize: size,
        height: height,
        letterSpacing: letterSpacing,
        color: color,
        fontWeight: weight,
        fontStyle: style,
        decoration: decoration,
        decorationColor: decorationColor,
        wordSpacing: wordSpacing,
        fontVariations: [FontVariation('wght', weight.value.toDouble())],
      );

  static TextStyle display({
    double size = 40,
    FontWeight weight = FontWeight.w500,
    double height = 0.98,
    double letterSpacing = -0.6,
    Color color = AppColors.ink,
    bool italic = false,
  }) =>
      TextStyle(
        fontFamily: 'CormorantGaramond',
        fontSize: size,
        height: height,
        letterSpacing: letterSpacing,
        color: color,
        fontWeight: weight,
        fontStyle: italic ? FontStyle.italic : FontStyle.normal,
        fontVariations: [FontVariation('wght', weight.value.toDouble())],
      );

  static TextStyle eyebrow({Color color = AppColors.primary, double size = 11.5}) => manrope(
        size: size,
        weight: FontWeight.w700,
        letterSpacing: 1.9,
        height: 1.3,
        color: color,
      );
}

/// Soft, diffuse, rose-tinted shadows (never hard black).
const List<BoxShadow> kSoftShadow = [
  BoxShadow(color: Color(0x14C92A63), blurRadius: 32, offset: Offset(0, 14)),
  BoxShadow(color: Color(0x0A2A1720), blurRadius: 8, offset: Offset(0, 2)),
];

const List<BoxShadow> kCardShadow = [
  BoxShadow(color: Color(0x0FC92A63), blurRadius: 24, offset: Offset(0, 10)),
  BoxShadow(color: Color(0x082A1720), blurRadius: 4, offset: Offset(0, 1)),
];

class AppTheme {
  const AppTheme._();

  static ThemeData light() {
    const scheme = ColorScheme.light(
      primary: AppColors.primary,
      onPrimary: Colors.white,
      secondary: AppColors.ink,
      onSecondary: Colors.white,
      surface: AppColors.cream,
      onSurface: AppColors.ink,
      error: AppColors.danger,
      onError: Colors.white,
      outline: AppColors.rose,
    );

    final base = ThemeData(useMaterial3: true, colorScheme: scheme, scaffoldBackgroundColor: AppColors.cream);

    final textTheme = base.textTheme.copyWith(
      bodyLarge: AppType.manrope(size: 16, height: 1.65, color: AppColors.inkSoft),
      bodyMedium: AppType.manrope(size: 15, height: 1.6, color: AppColors.inkSoft),
      bodySmall: AppType.manrope(size: 13, height: 1.5, color: AppColors.muted),
      titleLarge: AppType.display(size: 28, weight: FontWeight.w600, height: 1.05),
      titleMedium: AppType.manrope(size: 17, weight: FontWeight.w700, height: 1.3, color: AppColors.ink),
      titleSmall: AppType.manrope(size: 14, weight: FontWeight.w700, height: 1.3, color: AppColors.ink),
      labelLarge: AppType.manrope(size: 15, weight: FontWeight.w700, color: AppColors.ink, height: 1.2),
      labelMedium: AppType.manrope(size: 13, weight: FontWeight.w700, color: AppColors.ink, height: 1.2),
      labelSmall: AppType.manrope(size: 12, weight: FontWeight.w600, color: AppColors.inkSoft, height: 1.3),
      displayLarge: AppType.display(size: 46, weight: FontWeight.w500),
      displayMedium: AppType.display(size: 40, weight: FontWeight.w500),
      displaySmall: AppType.display(size: 32, weight: FontWeight.w500, height: 1.02),
      headlineMedium: AppType.display(size: 32, weight: FontWeight.w500, height: 1.02),
      headlineSmall: AppType.display(size: 26, weight: FontWeight.w600, height: 1.05),
    );

    return base.copyWith(
      textTheme: textTheme,
      primaryColor: AppColors.primary,
      splashColor: const Color(0x22C92A63),
      highlightColor: const Color(0x11C92A63),
      dividerColor: AppColors.rose,
      dividerTheme: const DividerThemeData(color: AppColors.rose, thickness: 1, space: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.blush,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        hintStyle: AppType.manrope(size: 15, color: AppColors.muted, height: 1.4),
        labelStyle: AppType.manrope(size: 14, color: AppColors.inkSoft, height: 1.3),
        errorStyle: AppType.manrope(size: 12.5, color: AppColors.danger, height: 1.4, weight: FontWeight.w600),
        helperStyle: AppType.manrope(size: 12, color: AppColors.muted, height: 1.4),
        counterStyle: AppType.manrope(size: 11.5, color: AppColors.muted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.rose, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.rose, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.danger, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.danger, width: 1.8),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        side: const BorderSide(color: AppColors.petal, width: 1.6),
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? AppColors.primary : Colors.transparent,
        ),
        checkColor: const WidgetStatePropertyAll(Colors.white),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.ink,
        contentTextStyle: AppType.manrope(size: 14, color: AppColors.cream, height: 1.4, weight: FontWeight.w600),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.cream,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        showDragHandle: false,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.cream,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: AppType.display(size: 26, weight: FontWeight.w600),
        contentTextStyle: AppType.manrope(size: 15, color: AppColors.inkSoft),
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: AppColors.primary,
        selectionColor: Color(0x44C92A63),
        selectionHandleColor: AppColors.primary,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
      }),
    );
  }
}
