import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/aurix_colors.dart';

/// A glowing orb that grows with the voice level and slowly breathes.
class VoiceOrb extends StatefulWidget {
  const VoiceOrb({
    super.key,
    required this.level,
    this.size = 140,
    this.active = true,
    this.speaking = false,
  });

  /// Voice loudness, 0 to 1.
  final double level;
  final double size;
  final bool active;

  /// AURIX is speaking (cyan) instead of listening (purple).
  final bool speaking;

  @override
  State<VoiceOrb> createState() => _VoiceOrbState();
}

class _VoiceOrbState extends State<VoiceOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _breath.stop();
    } else if (!_breath.isAnimating) {
      _breath.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final main = widget.speaking ? AurixColors.cyan : AurixColors.purple;
    return AnimatedBuilder(
      animation: _breath,
      builder: (context, _) {
        final breath = widget.active ? _breath.value * 0.06 : 0.0;
        final scale = 0.82 + widget.level.clamp(0.0, 1.0) * 0.25 + breath;
        return SizedBox.square(
          dimension: widget.size,
          child: Center(
            child: AnimatedScale(
              scale: scale,
              duration: const Duration(milliseconds: 120),
              child: Container(
                width: widget.size * 0.8,
                height: widget.size * 0.8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: SweepGradient(
                    transform: GradientRotation(_breath.value * math.pi),
                    colors: [
                      main,
                      AurixColors.cyan,
                      AurixColors.purpleDeep,
                      main
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: main.withValues(alpha: widget.active ? 0.6 : 0.2),
                      blurRadius: 40,
                      spreadRadius: 4,
                    ),
                  ],
                ),
                child: Icon(
                  widget.speaking ? Icons.graphic_eq : Icons.mic,
                  color: Colors.white,
                  size: widget.size * 0.28,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
