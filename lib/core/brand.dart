import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

const deepTeal = Color(0xFF033E44);
const teal = Color(0xFF09B5C8);
const cyan = Color(0xFF27E0F5);
const mutedSurface = Color(0xFFF4FAFB);
const subtleBorder = Color(0xFFE1F3F5);
const imagotype = 'assets/brand/adne-imagotipo.png';
const logotype = 'assets/brand/adne-logotipo.png';

ThemeData brandTheme() {
  GoogleFonts.config.allowRuntimeFetching = false;
  const colors = ColorScheme.light(
    primary: deepTeal,
    onPrimary: Colors.white,
    secondary: teal,
    onSecondary: deepTeal,
    tertiary: cyan,
    onTertiary: deepTeal,
    surface: Colors.white,
    onSurface: deepTeal,
    onSurfaceVariant: deepTeal,
    surfaceContainerHighest: mutedSurface,
    outline: deepTeal,
    outlineVariant: subtleBorder,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: colors);
  TextStyle style(
    TextStyle? baseStyle, [
    FontWeight weight = FontWeight.w400,
  ]) => GoogleFonts.rubik(
    textStyle: baseStyle,
    color: deepTeal,
    fontWeight: weight,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
  final text = base.textTheme;
  return base.copyWith(
    scaffoldBackgroundColor: mutedSurface,
    textTheme: TextTheme(
      displayLarge: style(text.displayLarge, FontWeight.w700),
      displayMedium: style(text.displayMedium, FontWeight.w700),
      displaySmall: style(text.displaySmall, FontWeight.w700),
      headlineLarge: style(text.headlineLarge, FontWeight.w700),
      headlineMedium: style(text.headlineMedium, FontWeight.w700),
      headlineSmall: style(text.headlineSmall, FontWeight.w700),
      titleLarge: style(text.titleLarge, FontWeight.w600),
      titleMedium: style(text.titleMedium, FontWeight.w500),
      titleSmall: style(text.titleSmall, FontWeight.w500),
      bodyLarge: style(text.bodyLarge),
      bodyMedium: style(text.bodyMedium),
      bodySmall: style(text.bodySmall),
      labelLarge: style(text.labelLarge, FontWeight.w500),
      labelMedium: style(text.labelMedium, FontWeight.w500),
      labelSmall: style(text.labelSmall, FontWeight.w500),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: mutedSurface,
      foregroundColor: deepTeal,
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: subtleBorder,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: teal,
        foregroundColor: deepTeal,
        minimumSize: const Size(64, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: subtleBorder),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      floatingLabelBehavior: FloatingLabelBehavior.always,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
    ),
  );
}
