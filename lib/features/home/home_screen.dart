import 'package:flutter/material.dart';

import '../../app/build_info.dart';
import '../../app/theme/aurix_colors.dart';
import '../../core/widgets/aurix_background.dart';
import '../../core/widgets/aurix_logo.dart';
import '../../core/widgets/aurix_wordmark.dart';
import '../../core/widgets/glow_card.dart';
import 'upcoming_features.dart';

/// Day 1 home: who AURIX is, how far the build has come, and what is next.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  void _showComingSoon(UpcomingFeature feature) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(content: Text('${feature.title} arrives in ${feature.arrives}.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      key: const Key('home-screen'),
      body: AurixBackground(
        child: SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final side = constraints.maxWidth >= 600 ? 32.0 : 20.0;
              return CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(side, 12, side, 20),
                    sliver: SliverToBoxAdapter(child: _Header(pulse: _pulse)),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.symmetric(horizontal: side),
                    sliver: SliverToBoxAdapter(
                      child: _WelcomeCard(pulse: _pulse),
                    ),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(side, 16, side, 0),
                    sliver: const SliverToBoxAdapter(child: _ProgressCard()),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(side, 28, side, 12),
                    sliver: SliverToBoxAdapter(
                      child: Text(
                        'Coming to AURIX',
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(side, 0, side, 32 + bottomInset),
                    sliver: SliverGrid(
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 220,
                        mainAxisExtent: 150,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final feature = upcomingFeatures[index];
                          return _FeatureTile(
                            feature: feature,
                            onTap: () => _showComingSoon(feature),
                          );
                        },
                        childCount: upcomingFeatures.length,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.pulse});

  final Animation<double> pulse;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        AnimatedBuilder(
          animation: pulse,
          builder: (context, _) => AurixLogo(
            size: 40,
            rotation: pulse.value * 0.25,
            glow: 0.5 + 0.5 * pulse.value,
          ),
        ),
        const SizedBox(width: 10),
        const AurixWordmark(fontSize: 20),
        const Spacer(),
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: AurixColors.cyan.withValues(alpha: 0.5),
            ),
            color: AurixColors.cyan.withValues(alpha: 0.08),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text(
              'Day ${BuildInfo.devDay}',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: AurixColors.cyan,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        ),
      ],
    );
  }
}

class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard({required this.pulse});

  final Animation<double> pulse;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AnimatedBuilder(
      animation: pulse,
      builder: (context, child) => GlowCard(glow: pulse.value, child: child!),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Hello, I'm AURIX",
            style: textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            "Your personal AI life assistant. I'm being built one day at a "
            'time, and AI chat is the first big feature on the way.',
            style: textTheme.bodyLarge?.copyWith(
              color: AurixColors.textSecondary,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AurixColors.surface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AurixColors.outline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Development progress',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  'Day ${BuildInfo.devDay} of ${BuildInfo.plannedDays}',
                  style: textTheme.labelLarge?.copyWith(
                    color: AurixColors.cyan,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const _GradientProgressBar(value: BuildInfo.progress),
            const SizedBox(height: 14),
            Text(
              BuildInfo.nextUp,
              style: textTheme.bodyMedium?.copyWith(
                color: AurixColors.textSecondary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Build v${BuildInfo.version}',
              style: textTheme.labelSmall?.copyWith(
                color: AurixColors.textSecondary.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GradientProgressBar extends StatelessWidget {
  const _GradientProgressBar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    final shown = value.clamp(0.02, 1.0).toDouble();
    return SizedBox(
      height: 8,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AurixColors.surfaceHigh,
          borderRadius: BorderRadius.circular(99),
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: shown,
            heightFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: AurixColors.brand,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FeatureTile extends StatelessWidget {
  const _FeatureTile({required this.feature, required this.onTap});

  final UpcomingFeature feature;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: AurixColors.surface.withValues(alpha: 0.9),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AurixColors.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AurixColors.purple.withValues(alpha: 0.16),
                  boxShadow: [
                    BoxShadow(
                      color: AurixColors.purple.withValues(alpha: 0.35),
                      blurRadius: 16,
                      spreadRadius: -4,
                    ),
                  ],
                ),
                child: SizedBox.square(
                  dimension: 40,
                  child: Icon(feature.icon, color: AurixColors.cyan, size: 22),
                ),
              ),
              const Spacer(),
              Text(
                feature.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                feature.arrives,
                style: textTheme.labelMedium?.copyWith(
                  color: AurixColors.cyan.withValues(alpha: 0.85),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
