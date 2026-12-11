import 'package:flutter/material.dart';

/// AURIX brand colours: black background, deep purple and neon cyan accents.
abstract final class AurixColors {
  static const Color background = Color(0xFF05030A);
  static const Color surface = Color(0xFF0D0A18);
  static const Color surfaceHigh = Color(0xFF151024);
  static const Color outline = Color(0xFF2A2342);

  static const Color purple = Color(0xFF7B2FF7);
  static const Color purpleDeep = Color(0xFF3A0CA3);
  static const Color cyan = Color(0xFF00E5FF);

  static const Color textPrimary = Color(0xFFF2F4FF);
  static const Color textSecondary = Color(0xFFA9A4C4);

  static const Color success = Color(0xFF2EE6A6);
  static const Color warning = Color(0xFFFFC857);
  static const Color danger = Color(0xFFFF4D6D);

  /// Purple to cyan, used for the wordmark, borders and progress.
  static const LinearGradient brand = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [purple, cyan],
  );
}
