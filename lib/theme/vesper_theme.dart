import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Vesper design system tokens: Electric Lime & Near-Black.
///
/// Centralizes both the flagship dark palette and a complementary light-mode
/// palette while keeping distinct semantic hues for priorities, categories,
/// warnings, and errors.
class VesperColors {
  const VesperColors._();

  // Dark Mode Surfaces (Electric Lime & Black brand identity)
  static const Color oled = Color(0xFF121411); // Primary dark background
  static const Color backdrop = Color(0xFF0D0F0C); // Web frame backdrop
  static const Color surfaceBase = Color(0xFF161914); // Recessed / sheet surface
  static const Color surfaceElevated = Color(0xFF1E211B); // Card surfaces
  static const Color surfaceRaised = Color(0xFF262A22); // Active / raised controls
  static const Color surfaceHover = Color(0xFF2E332A);

  // Subtle Borders & Dividers
  static const Color hairline = Color(0xFF2A2F25);
  static const Color hairlineStrong = Color(0xFF343A2E); // Requested border/divider
  static const Color divider = Color(0xFF343A2E);

  // Primary Brand Accent: Electric Lime (#D5FA65)
  // Note: Existing token names are retained for backwards compatibility across screens.
  static const Color amber = Color(0xFFD5FA65);
  static const Color amberLight = Color(0xFFE5FC99);
  static const Color amberDeep = Color(0xFFA9CF38);
  static const Color amberMuted = Color(0xFF8CA640);
  static const Color amberSoft = Color(0x1FD5FA65);
  static const Color amberSoftStrong = Color(0x33D5FA65);

  // Dark Mode Typography
  static const Color textPrimary = Color(0xFFF4F5EF);
  static const Color textSecondary = Color(0xFF959B8D);
  static const Color textTertiary = Color(0xFF6D7366);
  static const Color textDisabled = Color(0xFF494E43);

  // Complementary Light Mode Surfaces & Text
  static const Color lightBackground = Color(0xFFF4F5EF);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceRaised = Color(0xFFEBEDE4);
  static const Color lightBorder = Color(0xFFD6DACB);
  static const Color lightAccent = Color(0xFF537000);
  static const Color lightTextPrimary = Color(0xFF171B10);
  static const Color lightTextSecondary = Color(0xFF5B6252);

  // Distinct Semantic Accents (priorities, categories, errors, warnings)
  static const Color sage = Color(0xFF7BC49A);
  static const Color sageSoft = Color(0x1F7BC49A);
  static const Color terracotta = Color(0xFFED7158);
  static const Color terracottaSoft = Color(0x1FED7158);
  static const Color sand = Color(0xFFCFC3A6);
  static const Color slate = Color(0xFF7FA3C2);
  static const Color pearl = Color(0xFFD8DBD2);

  static const List<Color> categoryPalette = <Color>[
    amber,
    sage,
    terracotta,
    slate,
    sand,
    pearl,
    Color(0xFFC89B6E), // Bronze
    Color(0xFF90AB75), // Olive
  ];

  /// Vibrant, harmonious palette for Timeline event & task colour coding.
  static const List<Color> eventPalette = <Color>[
    Color(0xFF4F9CF9), // Blue
    Color(0xFF9B7BF7), // Purple
    Color(0xFF4CC38A), // Green
    Color(0xFFF59E42), // Orange
    Color(0xFFF06EAA), // Pink
    Color(0xFF38BFD8), // Cyan
    Color(0xFFE8C547), // Yellow
    amber, // Lime
  ];

  static Color darkerAccent(Color base, [double amount = 0.22]) {
    return Color.lerp(base, Colors.black, amount) ?? base;
  }

  static String colorToHex(Color color) {
    final argb = color.toARGB32();
    return '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  static Color hexToColor(String hex) {
    final cleaned = hex.replaceAll('#', '');
    if (cleaned.length == 6) {
      return Color(int.parse('FF$cleaned', radix: 16));
    }
    if (cleaned.length == 8) {
      return Color(int.parse(cleaned, radix: 16));
    }
    return amber;
  }
}

class VesperText {
  const VesperText._();

  static TextStyle serif({
    double size = 32,
    FontWeight weight = FontWeight.w400,
    Color color = VesperColors.textPrimary,
    double letterSpacing = -0.4,
    double height = 1.12,
    FontStyle fontStyle = FontStyle.normal,
  }) {
    return GoogleFonts.instrumentSerif(
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
      fontStyle: fontStyle,
    );
  }

  static TextStyle sans({
    double size = 15,
    FontWeight weight = FontWeight.w400,
    Color color = VesperColors.textPrimary,
    double letterSpacing = -0.15,
    double height = 1.35,
    TextDecoration? decoration,
    Color? decorationColor,
  }) {
    return GoogleFonts.plusJakartaSans(
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
      decoration: decoration,
      decorationColor: decorationColor,
    );
  }

  static TextStyle mono({
    double size = 14,
    FontWeight weight = FontWeight.w500,
    Color color = VesperColors.textPrimary,
    double letterSpacing = 0.0,
    double height = 1.1,
  }) {
    return GoogleFonts.jetBrainsMono(
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static TextStyle label({
    double size = 11,
    FontWeight weight = FontWeight.w600,
    Color color = VesperColors.textTertiary,
    double letterSpacing = 1.1,
  }) {
    return GoogleFonts.plusJakartaSans(
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: letterSpacing,
      height: 1.2,
    );
  }
}

class VesperTheme {
  const VesperTheme._();

  static const SystemUiOverlayStyle overlayStyle = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: VesperColors.oled,
    systemNavigationBarIconBrightness: Brightness.light,
  );

  static const SystemUiOverlayStyle lightOverlayStyle = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
    systemNavigationBarColor: VesperColors.lightBackground,
    systemNavigationBarIconBrightness: Brightness.dark,
  );

  static ThemeData dark() {
    final baseTextTheme = GoogleFonts.plusJakartaSansTextTheme(
      ThemeData.dark().textTheme,
    ).apply(
      bodyColor: VesperColors.textPrimary,
      displayColor: VesperColors.textPrimary,
    );

    const colorScheme = ColorScheme.dark(
      brightness: Brightness.dark,
      primary: VesperColors.amber,
      onPrimary: Color(0xFF171B10),
      primaryContainer: VesperColors.amberSoftStrong,
      onPrimaryContainer: VesperColors.amberLight,
      secondary: VesperColors.sand,
      onSecondary: Color(0xFF171B10),
      surface: VesperColors.surfaceElevated,
      onSurface: VesperColors.textPrimary,
      onSurfaceVariant: VesperColors.textSecondary,
      error: VesperColors.terracotta,
      onError: Color(0xFF171B10),
      outline: VesperColors.hairlineStrong,
      outlineVariant: VesperColors.hairline,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: VesperColors.oled,
      canvasColor: VesperColors.oled,
      colorScheme: colorScheme,
      textTheme: baseTextTheme,
      splashColor: VesperColors.amber.withValues(alpha: 0.08),
      highlightColor: Colors.white.withValues(alpha: 0.04),
      dividerColor: VesperColors.hairlineStrong,
      appBarTheme: const AppBarTheme(
        backgroundColor: VesperColors.oled,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        systemOverlayStyle: overlayStyle,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: VesperColors.surfaceBase,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: VesperColors.surfaceBase,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        showDragHandle: false,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: VesperColors.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: VesperColors.hairlineStrong),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: VesperColors.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 10,
        shadowColor: Colors.black.withValues(alpha: 0.45),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: VesperColors.hairlineStrong),
        ),
        textStyle: VesperText.sans(
          size: 13.8,
          weight: FontWeight.w500,
          color: VesperColors.textPrimary,
        ),
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor:
              const WidgetStatePropertyAll(VesperColors.surfaceElevated),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          elevation: const WidgetStatePropertyAll(10),
          shadowColor:
              WidgetStatePropertyAll(Colors.black.withValues(alpha: 0.45)),
          padding: const WidgetStatePropertyAll(EdgeInsets.all(6)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(color: VesperColors.hairlineStrong),
            ),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: VesperColors.surfaceRaised,
        contentTextStyle: VesperText.sans(
          size: 13.5,
          weight: FontWeight.w500,
          color: VesperColors.textPrimary,
        ),
        actionTextColor: VesperColors.amber,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: VesperColors.hairlineStrong),
        ),
        elevation: 8,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: VesperColors.surfaceElevated,
        hintStyle: VesperText.sans(size: 14, color: VesperColors.textTertiary),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: VesperColors.hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: VesperColors.hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: VesperColors.amberMuted, width: 1.2),
        ),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: VesperColors.surfaceElevated,
        hourMinuteColor: VesperColors.surfaceRaised,
        hourMinuteTextColor: VesperColors.textPrimary,
        dayPeriodColor: VesperColors.amberSoftStrong,
        dayPeriodTextColor: VesperColors.amberLight,
        dialBackgroundColor: VesperColors.surfaceBase,
        dialHandColor: VesperColors.amber,
        dialTextColor: VesperColors.textPrimary,
        entryModeIconColor: VesperColors.amber,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: VesperColors.hairlineStrong),
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: VesperColors.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: VesperColors.surfaceBase,
        headerForegroundColor: VesperColors.textPrimary,
        todayBorder: const BorderSide(color: VesperColors.amber),
        todayForegroundColor: WidgetStateProperty.all(VesperColors.amberLight),
        dayForegroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const Color(0xFF171B10);
          }
          if (states.contains(WidgetState.disabled)) {
            return VesperColors.textDisabled;
          }
          return VesperColors.textPrimary;
        }),
        dayBackgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return VesperColors.amber;
          return Colors.transparent;
        }),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: VesperColors.hairlineStrong),
        ),
      ),
    );
  }

  /// Complementary light-mode palette preserving Electric Lime brand identity
  /// and crisp accessible contrast ratios.
  static ThemeData light() {
    final baseTextTheme = GoogleFonts.plusJakartaSansTextTheme(
      ThemeData.light().textTheme,
    ).apply(
      bodyColor: VesperColors.lightTextPrimary,
      displayColor: VesperColors.lightTextPrimary,
    );

    const colorScheme = ColorScheme.light(
      brightness: Brightness.light,
      primary: VesperColors.lightAccent,
      onPrimary: Colors.white,
      primaryContainer: VesperColors.amber,
      onPrimaryContainer: VesperColors.lightTextPrimary,
      secondary: VesperColors.lightTextSecondary,
      onSecondary: Colors.white,
      surface: VesperColors.lightSurface,
      onSurface: VesperColors.lightTextPrimary,
      onSurfaceVariant: VesperColors.lightTextSecondary,
      error: VesperColors.terracotta,
      onError: Colors.white,
      outline: VesperColors.lightBorder,
      outlineVariant: VesperColors.lightSurfaceRaised,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: VesperColors.lightBackground,
      canvasColor: VesperColors.lightBackground,
      colorScheme: colorScheme,
      textTheme: baseTextTheme,
      dividerColor: VesperColors.lightBorder,
      appBarTheme: const AppBarTheme(
        backgroundColor: VesperColors.lightBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        systemOverlayStyle: lightOverlayStyle,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: VesperColors.lightSurface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: VesperColors.lightSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: VesperColors.lightSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: VesperColors.lightBorder),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: VesperColors.lightSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: VesperColors.lightBorder),
        ),
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor:
              const WidgetStatePropertyAll(VesperColors.lightSurface),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          elevation: const WidgetStatePropertyAll(8),
          padding: const WidgetStatePropertyAll(EdgeInsets.all(6)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(color: VesperColors.lightBorder),
            ),
          ),
        ),
      ),
    );
  }
}
