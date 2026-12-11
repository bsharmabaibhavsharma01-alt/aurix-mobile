import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme/aurix_colors.dart';

/// Three dots that rise one after another while AURIX is thinking.
class TypingDots extends StatefulWidget {
  const TypingDots({super.key});

  @override
  State<TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<TypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Still dots when the phone asks for fewer animations.
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 0.25;
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'AURIX is typing',
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Builder(
                  builder: (context) {
                    final t = (_c.value - i * 0.18) % 1.0;
                    final lift = math.max(0.0, math.sin(t * math.pi * 2));
                    return Transform.translate(
                      offset: Offset(0, -5 * lift),
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color.lerp(
                            AurixColors.purple,
                            AurixColors.cyan,
                            lift,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
