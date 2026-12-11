import 'dart:math' as math;

import 'package:aurix/app/theme/aurix_colors.dart';
import 'package:aurix/app/theme/aurix_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// WCAG contrast ratio between two colours (1 to 21).
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  test('Theme is dark and uses the AURIX colours', () {
    final theme = AurixTheme.dark();
    expect(theme.brightness, Brightness.dark);
    expect(theme.scaffoldBackgroundColor, AurixColors.background);
    expect(theme.colorScheme.primary, AurixColors.cyan);
    expect(theme.colorScheme.secondary, AurixColors.purple);
  });

  test('Text stays readable on dark surfaces (WCAG AA or better)', () {
    expect(
      contrastRatio(AurixColors.textPrimary, AurixColors.background),
      greaterThanOrEqualTo(7.0),
    );
    expect(
      contrastRatio(AurixColors.textSecondary, AurixColors.background),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      contrastRatio(AurixColors.textSecondary, AurixColors.surface),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      contrastRatio(AurixColors.cyan, AurixColors.background),
      greaterThanOrEqualTo(4.5),
    );
  });
}
