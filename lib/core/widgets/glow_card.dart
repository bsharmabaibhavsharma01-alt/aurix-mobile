import 'package:flutter/material.dart';

import '../../app/theme/aurix_colors.dart';

/// A card with a purple-to-cyan border and a soft glow.
class GlowCard extends StatelessWidget {
  const GlowCard({
    super.key,
    this.padding = const EdgeInsets.all(20),
    this.glow = 0,
    this.radius = 22,
    required this.child,
  });

  final EdgeInsetsGeometry padding;

  /// Glow strength from 0 to 1 (animate it for a breathing effect).
  final double glow;
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const border = 1.2;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: AurixColors.brand,
        boxShadow: [
          BoxShadow(
            color: AurixColors.purple.withValues(alpha: 0.22 + 0.18 * glow),
            blurRadius: 24 + 12 * glow,
            spreadRadius: -6,
          ),
          BoxShadow(
            color: AurixColors.cyan.withValues(alpha: 0.10 + 0.12 * glow),
            blurRadius: 30,
            spreadRadius: -10,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(border),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AurixColors.surface,
            borderRadius: BorderRadius.circular(radius - border),
          ),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}
