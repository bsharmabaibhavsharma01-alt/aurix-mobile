import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/aurix_colors.dart';

/// The AURIX mark: a glowing purple-to-cyan ring around a neon "A".
/// Same drawing as the app icon (tooling/branding/make_icons.py).
class AurixLogo extends StatelessWidget {
  const AurixLogo({
    super.key,
    this.size = 120,
    this.rotation = 0,
    this.glow = 1,
  });

  final double size;

  /// Ring rotation: 0 to 1 is one full turn.
  final double rotation;

  /// Glow strength from 0 to 1.
  final double glow;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'AURIX logo',
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _AurixLogoPainter(rotation: rotation, glow: glow),
        ),
      ),
    );
  }
}

class _AurixLogoPainter extends CustomPainter {
  _AurixLogoPainter({required this.rotation, required this.glow});

  final double rotation;
  final double glow;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final ringRadius = r * 0.78;
    final ringRect = Rect.fromCircle(center: center, radius: ringRadius);
    final sweep = SweepGradient(
      colors: const [AurixColors.purple, AurixColors.cyan, AurixColors.purple],
      transform: GradientRotation(rotation * 2 * math.pi),
    );
    final blur = math.max(0.5, r * 0.16 * glow);

    // Ring: soft glow, then the sharp line.
    canvas.drawCircle(
      center,
      ringRadius,
      Paint()
        ..shader = sweep.createShader(ringRect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.14
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
    );
    canvas.drawCircle(
      center,
      ringRadius,
      Paint()
        ..shader = sweep.createShader(ringRect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.065,
    );

    // The "A".
    final letter = Path()
      ..moveTo(center.dx - r * 0.32, center.dy + r * 0.38)
      ..lineTo(center.dx, center.dy - r * 0.42)
      ..lineTo(center.dx + r * 0.32, center.dy + r * 0.38);
    canvas.drawPath(
      letter,
      Paint()
        ..color = AurixColors.cyan.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.17
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur * 0.8),
    );
    canvas.drawPath(
      letter,
      Paint()
        ..color = AurixColors.cyan
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.10
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Crossbar.
    final barY = center.dy + r * 0.10;
    canvas.drawLine(
      Offset(center.dx - r * 0.13, barY),
      Offset(center.dx + r * 0.13, barY),
      Paint()
        ..color = AurixColors.purple
        ..strokeWidth = r * 0.085
        ..strokeCap = StrokeCap.round,
    );

    // Orbit dot on the ring.
    final angle = rotation * 2 * math.pi - math.pi / 2;
    final dot =
        center + Offset(math.cos(angle), math.sin(angle)) * ringRadius;
    canvas.drawCircle(
      dot,
      r * 0.13,
      Paint()
        ..color = AurixColors.cyan.withValues(alpha: 0.6)
        ..maskFilter =
            MaskFilter.blur(BlurStyle.normal, math.max(0.5, r * 0.09)),
    );
    canvas.drawCircle(dot, r * 0.055, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_AurixLogoPainter oldDelegate) =>
      oldDelegate.rotation != rotation || oldDelegate.glow != glow;
}
