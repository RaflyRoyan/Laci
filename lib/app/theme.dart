import 'package:flutter/material.dart';

/// Token design system Laci.
const Color kInk = Color(0xFF1F2A44);
const Color kBrass = Color(0xFFC8A35A);
const Color kCanvasLight = Color(0xFFECEEF2);
const Color kCanvasDark = Color(0xFF101318);

// Dipakai juga oleh kode lama.
const Color kSeedColor = kInk;
const Color kPaperColor = kCanvasLight;

const double kRadiusCard = 24; // kartu dokumen
const double kRadiusLarge = 16; // panel, tombol
const double kRadiusSmall = 12; // field, thumbnail

const double kGapS = 8;
const double kGapM = 16;
const double kGapL = 24;

/// Angka sejajar rapi untuk nomor dokumen.
const TextStyle kNumberStyle = TextStyle(
  fontFeatures: [FontFeature.tabularFigures()],
);

ThemeData buildLightTheme() => _build(
  ColorScheme.fromSeed(seedColor: kInk).copyWith(
    primary: kInk,
    onPrimary: Colors.white,
    primaryContainer: const Color(0xFFDCE2F0),
    onPrimaryContainer: kInk,
    secondary: const Color(0xFF8A6B22),
    tertiaryContainer: const Color(0xFFF6E6B8),
    onTertiaryContainer: const Color(0xFF4A3A0E),
    surface: kCanvasLight,
    surfaceContainerLowest: Colors.white,
    surfaceContainerHighest: const Color(0xFFDFE2E9),
  ),
);

ThemeData buildDarkTheme() => _build(
  ColorScheme.fromSeed(seedColor: kInk, brightness: Brightness.dark).copyWith(
    primary: const Color(0xFFC3CEEA),
    onPrimary: kInk,
    surface: kCanvasDark,
    surfaceContainerLowest: const Color(0xFF181C24),
    surfaceContainerHighest: const Color(0xFF232833),
  ),
);

ThemeData _build(ColorScheme scheme) {
  final base = ThemeData(useMaterial3: true, colorScheme: scheme);
  final t = base.textTheme;
  final pill = RoundedRectangleBorder(borderRadius: BorderRadius.circular(999));
  OutlineInputBorder border(Color c, [double w = 0]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(kRadiusLarge),
    borderSide: w == 0 ? BorderSide.none : BorderSide(color: c, width: w),
  );
  return base.copyWith(
    scaffoldBackgroundColor: scheme.surface,
    textTheme: t.copyWith(
      headlineMedium: t.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.6),
      headlineSmall: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.4),
      titleLarge: t.titleLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.3),
      titleMedium: t.titleMedium?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.1),
      labelMedium: t.labelMedium?.copyWith(
        color: scheme.onSurfaceVariant,
        fontWeight: FontWeight.w500,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      scrolledUnderElevation: 0,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: t.titleLarge?.copyWith(
        color: scheme.onSurface,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.4,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        backgroundColor: scheme.surfaceContainerLowest,
        foregroundColor: scheme.onSurface,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kRadiusLarge)),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: scheme.primary,
      foregroundColor: scheme.onPrimary,
      elevation: 6,
      shape: pill,
      extendedTextStyle: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.1),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(88, 52),
        shape: pill,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(88, 52),
        shape: pill,
        side: BorderSide(color: scheme.outlineVariant),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLowest,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      border: border(Colors.transparent),
      enabledBorder: border(Colors.transparent),
      focusedBorder: border(scheme.primary, 2),
      errorBorder: border(scheme.error, 1.5),
      focusedErrorBorder: border(scheme.error, 2),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kRadiusLarge)),
    ),
  );
}
