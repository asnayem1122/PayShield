// ignore: deprecated_member_use
import 'package:flutter/material.dart';

class SentinelColors {
  const SentinelColors._();

  static const Color surfaceCanvas = Color(0xFFF8FAFC);
  static const Color surfaceCard = Color(0xFFFFFFFF);
  static const Color borderSubtle = Color(0xFFE2E8F0);
  static const Color inkPrimary = Color(0xFF0F172A);
  static const Color inkSecondary = Color(0xFF475569);

  // WCAG AA compliant text & solid button fills
  static const Color emeraldPrimary = Color(0xFF047857); // 5.22:1 on #FFF, 4.99:1 on #F8FAFC
  static const Color emeraldAccent = Color(0xFF059669); // >= 3:1 borders/icons only
  static const Color emeraldBadgeBg = Color(0xFFECFDF5);
  static const Color emeraldBadgeFg = Color(0xFF065F46); // 7.35:1

  static const Color amberTextFill = Color(0xFFB45309); // 5.00:1 on #FFF, 4.78:1 on #F8FAFC
  static const Color amberAccent = Color(0xFFD97706); // >= 3:1 borders/icons only
  static const Color amberBadgeBg = Color(0xFFFFFBEB);
  static const Color amberBadgeFg = Color(0xFF92400E); // 6.87:1

  static const Color crimsonDanger = Color(0xFFDC2626); // 4.83:1 on #FFF, 4.62:1 on #F8FAFC
  static const Color crimsonBadgeBg = Color(0xFFFEF2F2);
  static const Color crimsonBadgeFg = Color(0xFF991B1B); // 7.68:1
}

ThemeData buildPrecisionSentinelTheme() {
  const colorScheme = ColorScheme(
    brightness: Brightness.light,
    primary: SentinelColors.emeraldPrimary,
    onPrimary: Colors.white,
    primaryContainer: SentinelColors.emeraldBadgeBg,
    onPrimaryContainer: SentinelColors.emeraldBadgeFg,
    secondary: SentinelColors.inkPrimary,
    onSecondary: Colors.white,
    secondaryContainer: SentinelColors.borderSubtle,
    onSecondaryContainer: SentinelColors.inkPrimary,
    tertiary: SentinelColors.amberTextFill,
    onTertiary: Colors.white,
    tertiaryContainer: SentinelColors.amberBadgeBg,
    onTertiaryContainer: SentinelColors.amberBadgeFg,
    error: SentinelColors.crimsonDanger,
    onError: Colors.white,
    errorContainer: SentinelColors.crimsonBadgeBg,
    onErrorContainer: SentinelColors.crimsonBadgeFg,
    surface: SentinelColors.surfaceCard,
    onSurface: SentinelColors.inkPrimary,
    onSurfaceVariant: SentinelColors.inkSecondary,
    outline: SentinelColors.borderSubtle,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: SentinelColors.surfaceCanvas,
    appBarTheme: const AppBarTheme(
      backgroundColor: SentinelColors.surfaceCard,
      foregroundColor: SentinelColors.inkPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: Border(
        bottom: BorderSide(color: SentinelColors.borderSubtle),
      ),
    ),
    cardTheme: CardThemeData(
      color: SentinelColors.surfaceCard,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: SentinelColors.borderSubtle),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: SentinelColors.surfaceCard,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: SentinelColors.borderSubtle),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: SentinelColors.borderSubtle),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(
          color: SentinelColors.emeraldPrimary,
          width: 1.5,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        side: const BorderSide(color: SentinelColors.borderSubtle),
      ),
    ),
  );
}
