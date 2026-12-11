import 'package:flutter/material.dart';

import '../../app/theme/aurix_colors.dart';
import '../design/aurix_tokens.dart';

enum AurixTone { info, accent, success, warning, danger }

/// Small pill label, for example "Day 2" or "Coming soon".
class AurixBadge extends StatelessWidget {
  const AurixBadge(
      {super.key, required this.label, this.tone = AurixTone.info});

  final String label;
  final AurixTone tone;

  static Color colorOf(AurixTone tone) {
    switch (tone) {
      case AurixTone.info:
        return AurixColors.cyan;
      case AurixTone.accent:
        return AurixColors.purple;
      case AurixTone.success:
        return AurixColors.success;
      case AurixTone.warning:
        return AurixColors.warning;
      case AurixTone.danger:
        return AurixColors.danger;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = colorOf(tone);
    // Purple text is too dark on black, so the accent badge uses light text.
    final textColor =
        tone == AurixTone.accent ? AurixColors.textPrimary : color;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AurixRadius.pill),
        color: color.withValues(alpha: 0.12),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AurixSpacing.md,
          vertical: 6,
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: textColor,
                fontWeight: FontWeight.w600,
              ),
        ),
      ),
    );
  }
}
