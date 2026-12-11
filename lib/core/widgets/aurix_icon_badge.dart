import 'package:flutter/material.dart';

import '../../app/theme/aurix_colors.dart';

/// A neon icon inside a softly glowing purple circle.
class AurixIconBadge extends StatelessWidget {
  const AurixIconBadge({
    super.key,
    required this.icon,
    this.size = 40,
    this.color = AurixColors.cyan,
  });

  final IconData icon;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AurixColors.purple.withValues(alpha: 0.16),
        boxShadow: [
          BoxShadow(
            color: AurixColors.purple.withValues(alpha: 0.35),
            blurRadius: size * 0.4,
            spreadRadius: -4,
          ),
        ],
      ),
      child: SizedBox.square(
        dimension: size,
        child: Icon(icon, color: color, size: size * 0.55),
      ),
    );
  }
}
