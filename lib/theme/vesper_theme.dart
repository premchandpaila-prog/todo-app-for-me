import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Vesper design system tokens: True OLED Black & Warm Amber/Gold.
class VesperColors {
  const VesperColors._();

  // OLED Surfaces
  static const Color oled = Color(0xFF000000);
  static const Color backdrop = Color(0xFF060607);
  static const Color surfaceBase = Color(0xFF0A0A0C);
  static const Color surfaceElevated = Color(0xFF121215);
  static const Color surfaceRaised = Color(0xFF1A1A1E);
  static const Color surfaceHover = Color(0xFF232328);

  // Subtle Hairlines (never harsh colored borders)
  static const Color hairline = Color(0xFF1F1F24);
  static const Color hairlineStrong = Color(0xFF2F2F36);
  static const Color divider = Color(0xFF18181C);

  // Warm Amber / Gold Accents
  static const Color amber = Color(0xFFE5A93C);
  static const Color amberLight = Color(0xFFF3CA7B);
  static const Color amberDeep = Color(0xFFB98223);
  static const Color amberMuted = Color(0xFF8C6829);
  static const Color amberSoft = Color(0x1EE5A93C);
  static const Color amberSoftStrong = Color(0x33E5A93C);

  // Warm Typography
  static const Color textPrimary = Color(0xFFF5F1E9);
  static const Color textSecondary = Color(0xFFA0998C);
  static const Color textTertiary = Color(0xFF6B655B);
  static const Color textDisabled = Color(0xFF45413B);

  // Muted Luxury Semantic Accents
  static const Color sage = Color(0xFF82AB93);
  static const Color sageSoft = Color(0x1F82AB93);
  static const Color terracotta = Color(0xFFD96D55);
  static const Color terracottaSoft = Color(0x1FD96D55);
  static const Color sand = Color(0xFFC9B699);
  static const Color slate = Color(0xFF7D92A6);
  static const Color pearl = Color(0xFFD4CFC7);

  static const List<Color> categoryPalette = <Color>[
    amber,
    sage,
    terracotta,
    slate,
    sand,
    pearl,
    Color(0xFFC2956E), // Bronze
    Color(0xFF8B9B7E), // Olive
  ];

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
      onPrimary: VesperColors.oled,
      primaryContainer: VesperColors.amberSoftStrong,
      onPrimaryContainer: VesperColors.amberLight,
      secondary: VesperColors.sand,
      onSecondary: VesperColors.oled,
      surface: VesperColors.surfaceElevated,
      onSurface: VesperColors.textPrimary,
      onSurfaceVariant: VesperColors.textSecondary,
      error: VesperColors.terracotta,
      onError: VesperColors.oled,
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
      dividerColor: VesperColors.hairline,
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
          side: const BorderSide(color: VesperColors.hairline),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: VesperColors.surfaceRaised,
        contentTextStyle: VesperText.sans(
          size: 13.5,
          weight: FontWeight.w500,
          color: VesperColors.textPrimary,
        ),
        actionTextColor: VesperColors.amberLight,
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
          side: const BorderSide(color: VesperColors.hairline),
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
          if (states.contains(WidgetState.selected)) return VesperColors.oled;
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
          side: const BorderSide(color: VesperColors.hairline),
        ),
      ),
    );
  }
}
