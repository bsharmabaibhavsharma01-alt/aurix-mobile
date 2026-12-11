import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/build_info.dart';
import '../../app/theme/aurix_colors.dart';
import '../../core/widgets/aurix_background.dart';
import '../../core/widgets/aurix_logo.dart';
import '../../core/widgets/aurix_wordmark.dart';

/// Animated launch screen: the ring spins up, the name glows in,
/// then [next] fades in.
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    required this.next,
    this.duration = const Duration(milliseconds: 2600),
  });

  final Widget next;
  final Duration duration;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _intro;
  late final AnimationController _spin;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _intro = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..forward();
    _spin = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
    _timer = Timer(widget.duration, _openNext);
  }

  void _openNext() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (context, animation, secondaryAnimation) => widget.next,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: animation.drive(CurveTween(curve: Curves.easeOut)),
            child: child,
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _intro.dispose();
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: AurixBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final logoSize = math.min(constraints.maxWidth * 0.42, 180.0);
              return AnimatedBuilder(
                animation: Listenable.merge([_intro, _spin]),
                builder: (context, _) {
                  final t = _intro.value;
                  final logo = const Interval(0.0, 0.55, curve: Curves.easeOutBack)
                      .transform(t);
                  final title =
                      const Interval(0.3, 0.75, curve: Curves.easeOut).transform(t);
                  final tagline =
                      const Interval(0.5, 0.95, curve: Curves.easeOut).transform(t);
                  final logoOpacity = logo.clamp(0.0, 1.0).toDouble();

                  return Column(
                    children: [
                      const Spacer(flex: 3),
                      Opacity(
                        opacity: logoOpacity,
                        child: Transform.scale(
                          scale: 0.7 + 0.3 * logo,
                          child: AurixLogo(
                            size: logoSize,
                            rotation: _spin.value,
                            glow: 0.6 + 0.4 * logoOpacity,
                          ),
                        ),
                      ),
                      const SizedBox(height: 32),
                      Opacity(
                        opacity: title,
                        child: Transform.translate(
                          offset: Offset(0, 14 * (1 - title)),
                          child: const AurixWordmark(fontSize: 38),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Opacity(
                        opacity: tagline,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Text(
                            'Your Personal AI Life Assistant',
                            textAlign: TextAlign.center,
                            style: textTheme.titleMedium?.copyWith(
                              color: AurixColors.textSecondary,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                      ),
                      const Spacer(flex: 4),
                      Opacity(
                        opacity: tagline,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 24),
                          child: Text(
                            'Day ${BuildInfo.devDay} build · v${BuildInfo.version}',
                            style: textTheme.labelMedium?.copyWith(
                              color: AurixColors.textSecondary
                                  .withValues(alpha: 0.8),
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}
