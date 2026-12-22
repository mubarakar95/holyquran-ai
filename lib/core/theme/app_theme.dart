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

  /// Text and icons on [accent].
  Color get onAccent => isDark ? const Color(0xFF06291A) : Colors.white;

  /// The deep green card that says what to do next, and the text on it.
  Color get hero => isDark ? const Color(0xFF12301F) : const Color(0xFF17351F);
  Color get onHero => const Color(0xFFF3F8F1);

  /// The edge under a raised button of [face].
  Color lip(Color face) => Color.lerp(face, Colors.black, isDark ? 0.42 : 0.26)!;
}

/// Text styles that carry the look: serif titles and small labels. Both use
/// fonts already on the device.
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
  static const double pad = 12;
  static const double section = 20;
}

/// Corners are concentric: a shape inside another has the outer radius less
/// the space between them, so both curves share one centre.
class AppRadius {
  static const double card = 26;

  /// Anything set directly inside a card's padding, and shapes standing alone.
  static const double tile = card - AppSpace.pad;
  static const double button = 16;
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

  /// A button that stands on a darker edge and sinks onto it when pressed.
  static ButtonStyle _raised(AppColors colors, {required Color face, required Color text, Color? edge}) {
    const depth = 4.0;
    return ButtonStyle(
      backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled) ? colors.muted : text,
      ),
      iconColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled) ? colors.muted : text,
      ),
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      shadowColor: const WidgetStatePropertyAll(Colors.transparent),
      side: const WidgetStatePropertyAll(BorderSide.none),
      minimumSize: const WidgetStatePropertyAll(Size(48, 48 + depth)),
      padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 16)),
      shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button))),
      textStyle: const WidgetStatePropertyAll(TextStyle(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: -0.2)),
      backgroundBuilder: (context, states, child) {
        final off = states.contains(WidgetState.disabled);
        final down = off || states.contains(WidgetState.pressed);
        final corners = BorderRadius.circular(AppRadius.button);
        final fill = off ? colors.border.withValues(alpha: 0.7) : face;
        return AnimatedPadding(
          duration: const Duration(milliseconds: 70),
          padding: EdgeInsets.only(top: down ? depth : 0),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: off ? Colors.transparent : edge ?? colors.lip(face),
              borderRadius: corners,
            ),
            child: Padding(
              padding: EdgeInsets.only(bottom: down ? 0 : depth),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: corners,
                  border: edge == null || off ? null : Border.all(color: edge, width: 1.2),
                ),
                child: child,
              ),
            ),
          ),
        );
      },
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
        style: _raised(colors, face: colors.accent, text: colors.onAccent),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colors.accent,
          foregroundColor: colors.onAccent,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: _raised(colors, face: colors.surface, text: colors.foreground, edge: colors.border),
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
