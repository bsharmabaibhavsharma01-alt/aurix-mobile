import 'package:flutter/material.dart';

import 'aurix_colors.dart';

/// App-wide theme. Day 2 extends this into the full design system.
abstract final class AurixTheme {
  static const String bodyFont = 'Inter';
  static const String displayFont = 'Orbitron';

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
      fontFamily: bodyFont,
      splashFactory: InkRipple.splashFactory,
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: AurixColors.textPrimary,
        displayColor: AurixColors.textPrimary,
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AurixColors.surfaceHigh,
        behavior: SnackBarBehavior.floating,
        contentTextStyle: TextStyle(
          fontFamily: bodyFont,
          fontSize: 14,
          color: AurixColors.textPrimary,
        ),
      ),
    );
  }
}
