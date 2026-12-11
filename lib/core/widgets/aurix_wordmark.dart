import 'package:flutter/material.dart';

import '../../app/theme/aurix_colors.dart';
import '../../app/theme/aurix_theme.dart';

/// "AURIX" in Orbitron with a purple-to-cyan gradient and a neon glow.
class AurixWordmark extends StatelessWidget {
  const AurixWordmark({super.key, this.fontSize = 40});

  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final spacing = fontSize * 0.28;
    final style = TextStyle(
      fontFamily: AurixTheme.displayFont,
      fontSize: fontSize,
      fontWeight: FontWeight.w900,
      letterSpacing: spacing,
      height: 1.0,
    );

    // Letter spacing adds space after the last letter; pad the left to centre it.
    return Padding(
      padding: EdgeInsets.only(left: spacing),
      child: Stack(
        alignment: Alignment.center,
        children: [
          ExcludeSemantics(
            child: Text(
              'AURIX',
              style: style.copyWith(
                color: AurixColors.cyan.withValues(alpha: 0.18),
                shadows: [
                  Shadow(
                    color: AurixColors.cyan.withValues(alpha: 0.75),
                    blurRadius: fontSize * 0.6,
                  ),
                  Shadow(
                    color: AurixColors.purple.withValues(alpha: 0.8),
                    blurRadius: fontSize * 1.1,
                  ),
                ],
              ),
            ),
          ),
          ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (bounds) => AurixColors.brand.createShader(bounds),
            child: Text('AURIX', style: style.copyWith(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
