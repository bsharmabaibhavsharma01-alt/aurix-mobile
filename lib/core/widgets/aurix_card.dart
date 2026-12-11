import 'package:flutter/material.dart';

import '../../app/theme/aurix_colors.dart';
import '../design/aurix_tokens.dart';

/// Standard dark card with a thin outline. Tappable when [onTap] is set.
/// For a highlighted card with a gradient border, use GlowCard.
class AurixCard extends StatelessWidget {
  const AurixCard({
    super.key,
    this.padding = const EdgeInsets.all(AurixSpacing.xl),
    this.onTap,
    required this.child,
  });

  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AurixColors.surface.withValues(alpha: 0.9),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AurixRadius.lg),
        side: const BorderSide(color: AurixColors.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
