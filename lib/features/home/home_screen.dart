import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/build_info.dart';
import '../../app/router.dart';
import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/widgets/aurix_background.dart';
import '../../core/widgets/aurix_badge.dart';
import '../../core/widgets/aurix_button.dart';
import '../../core/widgets/aurix_card.dart';
import '../../core/widgets/aurix_icon_badge.dart';
import '../../core/widgets/aurix_logo.dart';
import '../../core/widgets/aurix_wordmark.dart';
import '../../core/widgets/glow_card.dart';
import 'greeting.dart';
import 'upcoming_features.dart';

/// Home dashboard: greeting with live date and time, quick actions,
/// today's plan, build progress and what is coming next.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.clock = DateTime.now});

  /// Source of the current time (tests pass a fixed one).
  final DateTime Function() clock;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;
  late DateTime _now;
  Timer? _minuteTimer;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);
    _now = widget.clock();
    _scheduleNextMinute();
  }

  /// Refreshes the clock at the start of each new minute.
  void _scheduleNextMinute() {
    final wait = Duration(seconds: 60 - _now.second);
    _minuteTimer = Timer(wait, () {
      if (!mounted) return;
      setState(() => _now = widget.clock());
      _scheduleNextMinute();
    });
  }

  @override
  void dispose() {
    _minuteTimer?.cancel();
    _pulse.dispose();
    super.dispose();
  }

  void _showComingSoon(UpcomingFeature feature) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${feature.title} arrives in ${feature.arrives}.'),
        ),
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
              EdgeInsets row(double top) =>
                  EdgeInsets.fromLTRB(side, top, side, 0);

              return CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(side, 12, side, 0),
                    sliver: SliverToBoxAdapter(child: _Header(pulse: _pulse)),
                  ),
                  SliverPadding(
                    padding: row(AurixSpacing.xl),
                    sliver: SliverToBoxAdapter(
                      child: _GreetingCard(now: _now, pulse: _pulse),
                    ),
                  ),
                  SliverPadding(
                    padding: row(AurixSpacing.lg),
                    sliver: const SliverToBoxAdapter(child: _QuickActions()),
                  ),
                  SliverPadding(
                    padding: row(AurixSpacing.lg),
                    sliver: const SliverToBoxAdapter(child: _TodayCard()),
                  ),
                  SliverPadding(
                    padding: row(AurixSpacing.lg),
                    sliver: const SliverToBoxAdapter(child: _ProgressCard()),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(side, 28, side, 12),
                    sliver: SliverToBoxAdapter(
                      child: Text(
                        'Coming to AURIX',
                        style: textTheme.titleLarge,
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      side,
                      0,
                      side,
                      32 + bottomInset,
                    ),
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
        const AurixBadge(label: 'Day ${BuildInfo.devDay}'),
      ],
    );
  }
}

class _GreetingCard extends StatelessWidget {
  const _GreetingCard({required this.now, required this.pulse});

  final DateTime now;
  final Animation<double> pulse;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AnimatedBuilder(
      animation: pulse,
      builder: (context, child) => GlowCard(glow: pulse.value, child: child!),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  greetingFor(now),
                  key: const Key('home-greeting'),
                  style: textTheme.headlineSmall,
                ),
                const SizedBox(height: AurixSpacing.xs),
                Text(
                  formatLongDate(now),
                  key: const Key('home-date'),
                  style: textTheme.bodyLarge?.copyWith(
                    color: AurixColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AurixSpacing.md),
                Text(
                  formatTime(now),
                  key: const Key('home-time'),
                  style: textTheme.displaySmall?.copyWith(
                    color: AurixColors.cyan,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AurixSpacing.md),
          AurixIconBadge(icon: greetingIconFor(now), size: 56),
        ],
      ),
    );
  }
}

class _QuickAction {
  const _QuickAction(this.id, this.label, this.icon, this.route);

  final String id;
  final String label;
  final IconData icon;
  final String route;
}

const List<_QuickAction> _quickActions = [
  _QuickAction('chat', 'Ask AURIX', Icons.auto_awesome, AurixRoutes.chat),
  _QuickAction(
    'planner',
    'Plan day',
    Icons.event_note_outlined,
    AurixRoutes.planner,
  ),
  _QuickAction('study', 'Study', Icons.school_outlined, AurixRoutes.study),
  _QuickAction('design', 'Design', Icons.palette_outlined, AurixRoutes.design),
];

class _QuickActions extends StatelessWidget {
  const _QuickActions();

  void _open(BuildContext context, _QuickAction action) {
    // Tabs switch with go; full-screen pages open on top with push.
    if (action.route == AurixRoutes.design) {
      context.push(action.route);
    } else {
      context.go(action.route);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        for (var i = 0; i < _quickActions.length; i++) ...[
          if (i > 0) const SizedBox(width: AurixSpacing.sm),
          Expanded(
            child: AurixCard(
              key: Key('quick-${_quickActions[i].id}'),
              padding: const EdgeInsets.symmetric(
                vertical: AurixSpacing.md,
                horizontal: AurixSpacing.xs,
              ),
              onTap: () => _open(context, _quickActions[i]),
              child: Column(
                children: [
                  AurixIconBadge(icon: _quickActions[i].icon, size: 40),
                  const SizedBox(height: AurixSpacing.sm),
                  Text(
                    _quickActions[i].label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: textTheme.labelMedium,
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _TodayCard extends StatelessWidget {
  const _TodayCard();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AurixCard(
      key: const Key('home-today'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Today', style: textTheme.titleMedium)),
              const AurixBadge(label: '0 tasks', tone: AurixTone.accent),
            ],
          ),
          const SizedBox(height: AurixSpacing.md),
          Text(
            'Nothing planned yet. Tasks and reminders will show here '
            'once the Planner arrives in Month 3.',
            style: textTheme.bodyMedium?.copyWith(
              color: AurixColors.textSecondary,
            ),
          ),
          const SizedBox(height: AurixSpacing.lg),
          Align(
            alignment: Alignment.centerLeft,
            child: AurixButton(
              key: const Key('today-open-planner'),
              label: 'Open Planner',
              icon: Icons.calendar_today_outlined,
              variant: AurixButtonVariant.secondary,
              onPressed: () => context.go(AurixRoutes.planner),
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
    return AurixCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Development progress',
                  style: textTheme.titleMedium,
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
    return AurixCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AurixSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AurixIconBadge(icon: feature.icon),
          const Spacer(),
          Text(
            feature.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: textTheme.titleSmall?.copyWith(height: 1.25),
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
    );
  }
}
