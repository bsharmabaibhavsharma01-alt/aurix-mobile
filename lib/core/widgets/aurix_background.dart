import 'package:flutter/material.dart';

import '../../app/theme/aurix_colors.dart';

/// Black background with soft deep-purple and cyan light, shared by screens.
class AurixBackground extends StatelessWidget {
  const AurixBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AurixColors.background,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-0.9, -1.0),
            radius: 1.3,
            colors: [Color(0x593A0CA3), Color(0x003A0CA3)],
          ),
        ),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(1.1, 1.05),
              radius: 1.1,
              colors: [Color(0x2600E5FF), Color(0x0000E5FF)],
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
