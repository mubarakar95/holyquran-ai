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

  /// Top of the soft wash behind the tabs.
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
    background: Color(0xFFF1F2F5),
    foreground: Color(0xFF17181C),
    surface: Color(0xFFFFFFFF),
    border: Color(0xFFE1E3E8),
    muted: Color(0xFF54565F),
    accent: Color(0xFF0E895A),
    brightness: Brightness.light,
    pill: Color(0xFF1B1D21),
    onPill: Color(0xFFFFFFFF),
    wash: Color(0xFFDFE7F5),
  );

  static const creme = AppColors(
    background: Color(0xFFF4EEE3),
    foreground: Color(0xFF2C2419),
    surface: Color(0xFFFDF9F1),
    border: Color(0xFFE6DBC8),
    muted: Color(0xFF65594A),
    accent: Color(0xFF0B7A50),
    brightness: Brightness.light,
    pill: Color(0xFF2C2419),
    onPill: Color(0xFFF7F2E9),
    wash: Color(0xFFEBDDBF),
  );

  static const dark = AppColors(
    background: Color(0xFF000000),
    foreground: Color(0xFFF2F3F1),
    surface: Color(0xFF17171A),
    border: Color(0xFF2C2C31),
    muted: Color(0xFF9C9CA4),
    accent: Color(0xFF3CC98C),
    brightness: Brightness.dark,
    pill: Color(0xFFF4F5F7),
    onPill: Color(0xFF17181C),
    wash: Color(0xFF151B2B),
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

  /// Clear glass over the page, for small panes that need no rim.
  Color get glass => isDark ? const Color(0x24FFFFFF) : surface.withValues(alpha: 0.64);

  /// Text and icons on [accent].
  Color get onAccent => isDark ? const Color(0xFF06291A) : Colors.white;
}

/// Text styles that carry the look: large, light titles and small labels, in
/// the device's own font.
class AppText {
  static TextStyle display(Color color, {double size = 34}) => TextStyle(
        fontSize: size,
        height: 1.15,
        fontWeight: FontWeight.w500,
        letterSpacing: size * -0.03,
        color: color,
      );

  static TextStyle title(Color color, {double size = 20}) => TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        color: color,
      );

  static TextStyle eyebrow(Color color) => TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.3,
        color: color,
      );
}

/// Distances. Screens keep one narrow gutter, and what belongs together sits
/// one [gap] apart.
class AppSpace {
  static const double gutter = 14;
  static const double gap = 8;
  static const double pad = 14;
  static const double section = 20;
}

/// Corners are concentric: a shape inside another has the outer radius less
/// the space between them, so both curves share one centre.
class AppRadius {
  static const double card = 32;

  /// Anything set directly inside a card's padding, and shapes standing alone.
  static const double tile = card - AppSpace.pad;
  static const double pill = 100;

  static double inside(double outer, double space) => outer - space < 6 ? 6 : outer - space;
}

/// Colours that tell kinds of work apart, the same on every screen.
class AppTint {
  static const fresh = Color(0xFF16945F);
  static const recent = Color(0xFFDB8A1F);
  static const older = Color(0xFF3F74D1);
  static const plum = Color(0xFF8257C9);
  static const rose = Color(0xFFCB5070);
  static const teal = Color(0xFF14909B);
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

  static ButtonStyle _capsule(AppColors colors, {required Color face, required Color text, Color? edge}) =>
      FilledButton.styleFrom(
        backgroundColor: face,
        foregroundColor: text,
        disabledBackgroundColor: colors.border.withValues(alpha: 0.7),
        disabledForegroundColor: colors.muted,
        side: edge == null ? BorderSide.none : BorderSide(color: edge),
        minimumSize: const Size(48, 50),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: -0.2),
      );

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
      // Material spaces its letters for its own font; the device's sets tighter.
      textTheme: const TextTheme(
        bodyLarge: TextStyle(letterSpacing: 0),
        bodyMedium: TextStyle(letterSpacing: 0),
        bodySmall: TextStyle(letterSpacing: 0),
        labelLarge: TextStyle(letterSpacing: 0),
      ),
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
        backgroundColor: Colors.transparent,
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
        style: _capsule(colors, face: colors.pill, text: colors.onPill),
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
        style: _capsule(colors,
            face: colors.glass, text: colors.foreground, edge: colors.isDark ? const Color(0x33FFFFFF) : Colors.white),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: colors.accent, shape: stadium),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surface.withValues(alpha: 0.72),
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
