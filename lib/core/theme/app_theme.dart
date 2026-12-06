import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

enum AppThemeMode {
  light('light'),
  creme('creme'),
  dark('dark');

  final String value;
  const AppThemeMode(this.value);

  static AppThemeMode fromString(String val) {
    switch (val) {
      case 'creme':
        return AppThemeMode.creme;
      case 'dark':
        return AppThemeMode.dark;
      default:
        return AppThemeMode.light;
    }
  }
}

class AppColors {
  /// The page behind the mushaf and every screen.
  final Color background;
  final Color foreground;

  /// Cards, sheets and floating bars.
  final Color surface;
  final Color border;
  final Color muted;
  final Color accent;
  final Brightness brightness;

  /// Fill and text of the main pill button.
  final Color pill;
  final Color onPill;

  /// Top of the soft wash behind the Practice and You screens.
  final Color wash;

  const AppColors({
    required this.background,
    required this.foreground,
    required this.surface,
    required this.border,
    required this.muted,
    required this.accent,
    required this.brightness,
    required this.pill,
    required this.onPill,
    required this.wash,
  });

  static const light = AppColors(
    background: Color(0xFFFBFAF9),
    foreground: Color(0xFF1B2C22),
    surface: Color(0xFFFFFFFF),
    border: Color(0xFFE9E5E1),
    muted: Color(0xFF68746D),
    accent: Color(0xFF0E895A),
    brightness: Brightness.light,
    pill: Color(0xFF192E19),
    onPill: Color(0xFFF7F4F2),
    wash: Color(0xFFD6F8E0),
  );

  static const creme = AppColors(
    background: Color(0xFFF7F2E9),
    foreground: Color(0xFF2C2419),
    surface: Color(0xFFFDF9F1),
    border: Color(0xFFE6DBC8),
    muted: Color(0xFF786D5E),
    accent: Color(0xFF0B7A50),
    brightness: Brightness.light,
    pill: Color(0xFF2C2419),
    onPill: Color(0xFFF7F2E9),
    wash: Color(0xFFEBDDBF),
  );

  static const dark = AppColors(
    background: Color(0xFF0A0A0C),
    foreground: Color(0xFFF2F3F1),
    surface: Color(0xFF1D1D20),
    border: Color(0xFF313136),
    muted: Color(0xFF9C9CA4),
    accent: Color(0xFF3CC98C),
    brightness: Brightness.dark,
    pill: Color(0xFFEEF3EF),
    onPill: Color(0xFF14231A),
    wash: Color(0xFF17432F),
  );

  static AppColors fromMode(AppThemeMode mode) {
    switch (mode) {
      case AppThemeMode.creme:
        return creme;
      case AppThemeMode.dark:
        return dark;
      case AppThemeMode.light:
        return light;
    }
  }

  bool get isDark => brightness == Brightness.dark;
}

/// Text styles that carry the look: serif titles and small spaced mono labels.
/// Both use fonts already on the device.
class AppText {
  static TextStyle display(Color color, {double size = 34}) => TextStyle(
        fontFamily: 'Georgia',
        fontFamilyFallback: const ['serif'],
        fontSize: size,
        height: 1.15,
        letterSpacing: -0.8,
        color: color,
      );

  static TextStyle title(Color color, {double size = 20}) => TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        color: color,
      );

  static TextStyle eyebrow(Color color) => TextStyle(
        fontFamily: 'Menlo',
        fontFamilyFallback: const ['monospace'],
        fontSize: 11,
        letterSpacing: 1.2,
        color: color,
      );
}

class AppRadius {
  static const double card = 24;
  static const double tile = 18;
  static const double pill = 100;
}

class AppTheme {
  static SystemUiOverlayStyle overlayStyle(AppColors colors) {
    final icons = colors.isDark ? Brightness.light : Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: icons,
      statusBarBrightness: colors.brightness,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: icons,
    );
  }

  static ThemeData getTheme(AppThemeMode mode) {
    final colors = AppColors.fromMode(mode);
    const stadium = StadiumBorder();
    OutlineInputBorder field(Color color, [double width = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.tile),
          borderSide: BorderSide(color: color, width: width),
        );

    return ThemeData(
      brightness: colors.brightness,
      scaffoldBackgroundColor: colors.background,
      primaryColor: colors.accent,
      dividerColor: colors.border,
      dividerTheme: DividerThemeData(color: colors.border, thickness: 0.6, space: 1),
      splashFactory: InkSparkle.splashFactory,
      colorScheme: ColorScheme(
        brightness: colors.brightness,
        primary: colors.accent,
        onPrimary: colors.isDark ? colors.onPill : Colors.white,
        secondary: colors.accent,
        onSecondary: Colors.white,
        error: Colors.redAccent,
        onError: Colors.white,
        surface: colors.surface,
        onSurface: colors.foreground,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colors.background,
        foregroundColor: colors.foreground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: overlayStyle(colors),
        iconTheme: IconThemeData(color: colors.foreground),
        titleTextStyle: AppText.display(colors.foreground, size: 22),
      ),
      cardTheme: CardThemeData(
        color: colors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.card)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colors.pill,
          foregroundColor: colors.onPill,
          minimumSize: const Size(64, 50),
          shape: stadium,
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colors.pill,
          foregroundColor: colors.onPill,
          elevation: 0,
          shape: stadium,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.foreground,
          side: BorderSide(color: colors.border),
          shape: stadium,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: colors.accent, shape: stadium),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surface,
        border: field(colors.border),
        enabledBorder: field(colors.border),
        focusedBorder: field(colors.accent, 1.5),
        hintStyle: TextStyle(color: colors.muted, fontSize: 14),
        labelStyle: TextStyle(color: colors.muted),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll(Colors.white),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? colors.accent : colors.border,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      sliderTheme: SliderThemeData(activeTrackColor: colors.accent, thumbColor: colors.accent),
      chipTheme: ChipThemeData(
        backgroundColor: colors.surface,
        shape: stadium,
        side: BorderSide(color: colors.border),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.background,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.tile)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: colors.accent),
    );
  }
}
