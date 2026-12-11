import 'package:flutter/material.dart';

import 'aurix_colors.dart';

/// App-wide theme: colours, type scale and a few component defaults.
/// Reusable widgets live in lib/core/widgets (buttons, cards, badges, input).
abstract final class AurixTheme {
  static const String bodyFont = 'Inter';
  static const String displayFont = 'Orbitron';

  /// Bundled Hindi (Devanagari) font. Inter and Orbitron have no Hindi
  /// letters, so Flutter falls back to this one for them.
  static const String hindiFont = 'NotoSansDevanagari';
  static const List<String> fallbackFonts = [hindiFont];

  /// Fixed-width font for code in chat answers.
  static const String monoFont = 'JetBrainsMono';

  /// Type scale. Display styles use Orbitron; everything else uses Inter.
  static const TextTheme textTheme = TextTheme(
    displayLarge: TextStyle(
      fontFamily: displayFont,
      fontSize: 40,
      fontWeight: FontWeight.w900,
      letterSpacing: 2,
    ),
    displayMedium: TextStyle(
      fontFamily: displayFont,
      fontSize: 32,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.5,
    ),
    displaySmall: TextStyle(
      fontFamily: displayFont,
      fontSize: 26,
      fontWeight: FontWeight.w700,
      letterSpacing: 1,
    ),
    headlineLarge: TextStyle(
      fontFamily: bodyFont,
      fontSize: 28,
      fontWeight: FontWeight.w700,
    ),
    headlineMedium: TextStyle(
      fontFamily: bodyFont,
      fontSize: 24,
      fontWeight: FontWeight.w700,
    ),
    headlineSmall: TextStyle(
      fontFamily: bodyFont,
      fontSize: 22,
      fontWeight: FontWeight.w700,
    ),
    titleLarge: TextStyle(
      fontFamily: bodyFont,
      fontSize: 20,
      fontWeight: FontWeight.w700,
    ),
    titleMedium: TextStyle(
      fontFamily: bodyFont,
      fontSize: 16,
      fontWeight: FontWeight.w600,
    ),
    titleSmall: TextStyle(
      fontFamily: bodyFont,
      fontSize: 14,
      fontWeight: FontWeight.w600,
    ),
    bodyLarge: TextStyle(fontFamily: bodyFont, fontSize: 16, height: 1.45),
    bodyMedium: TextStyle(fontFamily: bodyFont, fontSize: 14, height: 1.4),
    bodySmall: TextStyle(fontFamily: bodyFont, fontSize: 12, height: 1.35),
    labelLarge: TextStyle(
      fontFamily: bodyFont,
      fontSize: 14,
      fontWeight: FontWeight.w600,
    ),
    labelMedium: TextStyle(
      fontFamily: bodyFont,
      fontSize: 12,
      fontWeight: FontWeight.w500,
    ),
    labelSmall: TextStyle(
      fontFamily: bodyFont,
      fontSize: 11,
      fontWeight: FontWeight.w500,
      letterSpacing: 0.3,
    ),
  );

  static ThemeData dark() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: AurixColors.cyan,
      onPrimary: AurixColors.background,
      secondary: AurixColors.purple,
      onSecondary: AurixColors.textPrimary,
      error: AurixColors.danger,
      onError: AurixColors.background,
      surface: AurixColors.surface,
      onSurface: AurixColors.textPrimary,
      outline: AurixColors.outline,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: AurixColors.background,
      // No fontFamily here: it would replace Orbitron in the display styles.
      textTheme: textTheme,
      fontFamilyFallback: fallbackFonts,
      splashFactory: InkRipple.splashFactory,
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: AurixColors.textPrimary,
        displayColor: AurixColors.textPrimary,
        fontFamilyFallback: fallbackFonts,
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AurixColors.surfaceHigh,
        behavior: SnackBarBehavior.floating,
        contentTextStyle: TextStyle(
          fontFamily: bodyFont,
          fontFamilyFallback: fallbackFonts,
          fontSize: 14,
          color: AurixColors.textPrimary,
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AurixColors.cyan,
      ),
      dividerColor: AurixColors.outline,
    );
  }
}
