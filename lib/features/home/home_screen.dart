import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/build_info.dart';
import '../../app/router.dart';
import '../../app/theme/aurix_colors.dart';
import '../../core/ai/ai_status.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/planner/phone_calendar.dart';
import '../../core/planner/planner.dart';
import '../../core/safety/safety.dart';
import '../../core/study/exams.dart';
import '../../core/study/homework.dart';
import '../../core/study/syllabus.dart';
import '../../core/study/today_plan.dart';
import '../../core/study/timetable.dart';
import '../../core/study/focus_timer.dart';
import '../planner/plan_format.dart';
import '../chat/chat_controller.dart';
import '../chat/chat_repository.dart';
import '../../core/settings/app_settings.dart';
import '../../core/settings/home_layout.dart';
import '../../core/goals/goals.dart';
import '../../core/routines/routines.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/widgets/aurix_background.dart';
import '../../core/widgets/aurix_badge.dart';
import '../../core/widgets/aurix_button.dart';
import '../../core/widgets/aurix_card.dart';
import '../../core/widgets/aurix_icon_badge.dart';
import '../../core/widgets/aurix_logo.dart';
import '../../core/widgets/aurix_wordmark.dart';
import '../../core/widgets/glow_card.dart';
import 'arrange_home.dart';
import 'greeting.dart';
import 'upcoming_features.dart';

/// Home dashboard: greeting with live date and time, quick actions,
/// today's plan, build progress and what is coming next.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key, this.clock = DateTime.now});

  /// Source of the current time (tests pass a fixed one).
  final DateTime Function() clock;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with TickerProviderStateMixin {
  late final AnimationController _pulse;

  /// Plays once when Home first opens: sections fade and rise one by one.
  late final AnimationController _entrance;
  bool _entranceStarted = false;
  late DateTime _now;
  Timer? _minuteTimer;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _now = widget.clock();
    _scheduleNextMinute();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_entranceStarted) return;
    _entranceStarted = true;
    // Respect the phone's "remove animations" setting.
    if (MediaQuery.disableAnimationsOf(context)) {
      _entrance.value = 1;
    } else {
      _entrance.forward();
    }
  }

  /// Pull-to-refresh: re-reads the time now; later it will reload tasks,
  /// reminders and news too.
  Future<void> _refresh() async {
    setState(() => _now = widget.clock());
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Home updated'),
          duration: Duration(seconds: 2),
        ),
      );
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
    _entrance.dispose();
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
    final settings = ref.watch(settingsProvider);
    final layout = ref.watch(homeLayoutProvider);

    return Scaffold(
      key: const Key('home-screen'),
      body: AurixBackground(
        child: SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Phones: 20 side padding. Big screens: content stays 640 wide.
              final width = constraints.maxWidth;
              final side = width > 720
                  ? (width - 640) / 2
                  : (width >= 600 ? 32.0 : 20.0);
              Widget enter(int order, Widget child) => _Entrance(
                    animation: _entrance,
                    order: order,
                    child: child,
                  );
              EdgeInsets row(double top) =>
                  EdgeInsets.fromLTRB(side, top, side, 0);

              return RefreshIndicator(
                color: AurixColors.cyan,
                backgroundColor: AurixColors.surfaceHigh,
                onRefresh: _refresh,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(side, 12, side, 0),
                      sliver: SliverToBoxAdapter(
                        child: enter(0, _Header(pulse: _pulse)),
                      ),
                    ),
                    SliverPadding(
                      padding: row(AurixSpacing.xl),
                      sliver: SliverToBoxAdapter(
                        child: enter(
                          1,
                          _GreetingCard(
                            now: _now,
                            pulse: _pulse,
                            settings: settings,
                          ),
                        ),
                      ),
                    ),
                    if (ref.watch(safetyProvider).emergencyStop)
                      SliverPadding(
                        padding: row(AurixSpacing.lg),
                        sliver: const SliverToBoxAdapter(child: _StopBanner()),
                      ),
                    // The cards, in the order and with the ones chosen in
                    // "Arrange Home".
                    for (final card in layout.shown)
                      ...switch (card) {
                        HomeCard.coming => [
                            SliverPadding(
                              padding: EdgeInsets.fromLTRB(side, 28, side, 12),
                              sliver: SliverToBoxAdapter(
                                child: enter(
                                  5,
                                  Text('Coming to AURIX',
                                      style: textTheme.titleLarge),
                                ),
                              ),
                            ),
                            SliverPadding(
                              padding: EdgeInsets.fromLTRB(side, 0, side, 0),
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
                                    return enter(
                                      6,
                                      _FeatureTile(
                                        feature: feature,
                                        onTap: () => _showComingSoon(feature),
                                      ),
                                    );
                                  },
                                  childCount: upcomingFeatures.length,
                                ),
                              ),
                            ),
                          ],
                        _ => [
                            SliverPadding(
                              padding: row(AurixSpacing.lg),
                              sliver: SliverToBoxAdapter(
                                child: enter(
                                  card == HomeCard.quick
                                      ? 2
                                      : (card == HomeCard.progress ? 4 : 3),
                                  switch (card) {
                                    HomeCard.quick => const _QuickActions(),
                                    HomeCard.ai => const _AiCard(),
                                    HomeCard.recent => const _RecentChatCard(),
                                    HomeCard.today => const _TodayCard(),
                                    HomeCard.habits => const _HabitsCard(),
                                    _ => const _ProgressCard(),
                                  },
                                ),
                              ),
                            ),
                          ],
                      },
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        side,
                        AurixSpacing.lg,
                        side,
                        32 + bottomInset,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: Center(
                          child: AurixButton(
                            key: const Key('home-arrange'),
                            label: 'Arrange Home',
                            icon: Icons.dashboard_customize_outlined,
                            variant: AurixButtonVariant.ghost,
                            onPressed: () => showArrangeHome(context),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Fades and lifts a section into place; later sections start a bit later.
class _Entrance extends StatelessWidget {
  const _Entrance({
    required this.animation,
    required this.order,
    required this.child,
  });

  final Animation<double> animation;
  final int order;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final begin = (order * 0.08).clamp(0.0, 0.6).toDouble();
    final curve = Interval(begin, begin + 0.4, curve: Curves.easeOutCubic);
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final t = curve.transform(animation.value);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 16 * (1 - t)),
            child: child,
          ),
        );
      },
      child: child,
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
        // Shrinks a little with very large text and three-digit days.
        const Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: AurixWordmark(fontSize: 20),
          ),
        ),
        const Spacer(),
        const FittedBox(
          fit: BoxFit.scaleDown,
          child: AurixBadge(label: 'Day ${BuildInfo.devDay}'),
        ),
        const SizedBox(width: AurixSpacing.xs),
        IconButton(
          key: const Key('home-settings'),
          tooltip: 'Settings',
          icon: const Icon(
            Icons.settings_outlined,
            color: AurixColors.textSecondary,
          ),
          onPressed: () => context.push(AurixRoutes.settings),
        ),
      ],
    );
  }
}

class _GreetingCard extends StatelessWidget {
  const _GreetingCard({
    required this.now,
    required this.pulse,
    required this.settings,
  });

  final DateTime now;
  final Animation<double> pulse;
  final AppSettings settings;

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
                  greetingFor(
                    now,
                    language: settings.language,
                    name: settings.firstName,
                  ),
                  key: const Key('home-greeting'),
                  style: textTheme.headlineSmall,
                ),
                const SizedBox(height: AurixSpacing.xs),
                Text(
                  formatLongDate(now, language: settings.language),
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
  _QuickAction('talk', 'Talk', Icons.graphic_eq, AurixRoutes.voice),
];

class _QuickActions extends StatelessWidget {
  const _QuickActions();

  void _open(BuildContext context, _QuickAction action) {
    // Tabs switch with go; full-screen pages open on top with push.
    if (action.route == AurixRoutes.voice) {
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
                    maxLines: 2,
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

class _StopBanner extends StatelessWidget {
  const _StopBanner();

  @override
  Widget build(BuildContext context) {
    return Material(
      key: const Key('home-stop-banner'),
      color: AurixColors.danger.withValues(alpha: 0.18),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AurixRadius.md),
        side: const BorderSide(color: AurixColors.danger),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AurixRadius.md),
        onTap: () => context.push(AurixRoutes.safety),
        child: const Padding(
          padding: EdgeInsets.all(AurixSpacing.lg),
          child: Row(
            children: [
              Icon(Icons.front_hand, color: AurixColors.danger),
              SizedBox(width: AurixSpacing.md),
              Expanded(
                child: Text(
                  'Emergency stop is on. AURIX is paused. Tap to turn it off.',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shows whether AURIX's AI brain is ready, with a shortcut to chat or to
/// add a key.
class _AiCard extends ConsumerWidget {
  const _AiCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(aiStatusProvider);
    final textTheme = Theme.of(context).textTheme;
    return AurixCard(
      key: const Key('home-ai'),
      padding: const EdgeInsets.all(AurixSpacing.lg),
      onTap: () => status.needsKey
          ? context.push(AurixRoutes.settings)
          : context.go(AurixRoutes.chat),
      child: Row(
        children: [
          AurixIconBadge(
            icon: status.ready ? Icons.psychology_alt : Icons.key_outlined,
            color: status.ready ? AurixColors.cyan : AurixColors.warning,
          ),
          const SizedBox(width: AurixSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('AI brain', style: textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(
                  status.label,
                  key: const Key('home-ai-status'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: status.ready
                        ? AurixColors.success
                        : AurixColors.warning,
                  ),
                ),
              ],
            ),
          ),
          AurixBadge(
            label: status.needsKey ? 'Add key' : 'Ask',
            tone: status.needsKey ? AurixTone.warning : AurixTone.info,
          ),
        ],
      ),
    );
  }
}

/// The latest saved chat, one tap to continue it. Hidden when there is none.
class _RecentChatCard extends ConsumerWidget {
  const _RecentChatCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(conversationsProvider).value ?? const [];
    if (list.isEmpty) return const SizedBox.shrink();
    final recent = [...list]
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final c = recent.first;
    final textTheme = Theme.of(context).textTheme;
    return AurixCard(
      key: const Key('home-recent-chat'),
      padding: const EdgeInsets.all(AurixSpacing.lg),
      onTap: () async {
        await ref.read(chatProvider.notifier).open(c.id);
        if (context.mounted) context.go(AurixRoutes.chat);
      },
      child: Row(
        children: [
          const AurixIconBadge(icon: Icons.forum_outlined),
          const SizedBox(width: AurixSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Continue chat',
                    style: textTheme.labelMedium?.copyWith(
                      color: AurixColors.textSecondary,
                    )),
                Text(
                  c.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall,
                ),
                if (c.preview.isNotEmpty)
                  Text(
                    c.preview,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: AurixColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AurixColors.textSecondary),
        ],
      ),
    );
  }
}

class _TodayCard extends ConsumerWidget {
  const _TodayCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final now = ref.watch(plannerClockProvider)();
    final today = todayItems(ref.watch(plannerProvider), now);
    final events = ref.watch(phoneEventsProvider).on(now);
    final nextExam = upcomingExams(ref.watch(examsProvider), now).firstOrNull;
    final classes = ref.watch(timetableProvider);
    final nowClass = currentClass(classes, now);
    final upClass = nextClass(classes, now);
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final plan = todayPlan(
        ref.watch(examsProvider), ref.watch(syllabusProvider), now);
    final homeworkSoon = openHomework(ref.watch(plannerProvider))
        .where((i) => i.due != null && !i.due!.isAfter(tomorrow))
        .length;
    final focus = ref.watch(focusTimerProvider);
    return AurixCard(
      key: const Key('home-today'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Today', style: textTheme.titleMedium)),
              AurixBadge(
                key: const Key('home-today-count'),
                label: today.length == 1 ? '1 item' : '${today.length} items',
                tone: today.any((i) => isOverdue(i, now))
                    ? AurixTone.warning
                    : AurixTone.accent,
              ),
            ],
          ),
          const SizedBox(height: AurixSpacing.md),
          if (today.isEmpty && events.isEmpty)
            Text(
              'Nothing planned for today. Tell AURIX "remind me to … at 5 '
              'pm", or add it in Planner.',
              style: textTheme.bodyMedium?.copyWith(
                color: AurixColors.textSecondary,
              ),
            )
          else
            for (final i in today.take(4))
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Icon(
                      switch (i.kind) {
                        PlanKind.task => Icons.check_circle_outline,
                        PlanKind.reminder => Icons.notifications_none,
                        PlanKind.alarm => Icons.alarm,
                      },
                      size: 18,
                      color: isOverdue(i, now)
                          ? AurixColors.warning
                          : AurixColors.cyan,
                    ),
                    const SizedBox(width: AurixSpacing.sm),
                    Expanded(
                      child: Text(
                        i.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyMedium,
                      ),
                    ),
                    Text(
                      whenText(i, now).replaceFirst('Today, ', ''),
                      style: textTheme.bodySmall?.copyWith(
                        color: AurixColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
          if (nowClass != null || upClass != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                nowClass != null
                    ? '🏫 Now: ${nowClass.subject} until ${clockText(nowClass.end)}'
                    : '🏫 Next class: ${upClass!.$1.subject} '
                        '${classDayText(upClass.$2, now)} at ${clockText(upClass.$1.start)}',
                key: const Key('home-class'),
                style: textTheme.bodySmall,
              ),
            ),
          if (plan.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                '🎯 Study today: ${plan.first.revise ? 'revise ' : ''}${plan.first.chapter.name}'
                '${plan.length > 1 ? ' (+${plan.length - 1} more in Study)' : ''}',
                key: const Key('home-plan'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall,
              ),
            ),
          if (homeworkSoon > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                '📚 $homeworkSoon homework due by tomorrow',
                key: const Key('home-homework'),
                style: textTheme.bodySmall,
              ),
            ),
          if (nextExam != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                '📝 Next exam: ${nextExam.subject} ${whenExam(nextExam, now)}',
                key: const Key('home-exam'),
                style: textTheme.bodySmall,
              ),
            ),
          if (events.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                '📅 ${events.length == 1 ? '1 event' : '${events.length} events'} '
                'in your phone calendar, first: ${events.first.title} '
                '(${eventTime(events.first)})',
                key: const Key('home-events'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall,
              ),
            ),
          if (focus.sessionsToday > 0)
            Text(
              'Focus today: ${focus.minutesToday} minutes',
              key: const Key('home-focus'),
              style: textTheme.bodySmall?.copyWith(
                color: AurixColors.textSecondary,
              ),
            ),
          const SizedBox(height: AurixSpacing.lg),
          Wrap(
            spacing: AurixSpacing.sm,
            runSpacing: AurixSpacing.sm,
            children: [
              AurixButton(
                key: const Key('today-open-planner'),
                label: 'Open Planner',
                icon: Icons.calendar_today_outlined,
                variant: AurixButtonVariant.secondary,
                onPressed: () => context.go(AurixRoutes.planner),
              ),
              AurixButton(
                key: const Key('today-news'),
                label: 'News',
                icon: Icons.newspaper,
                variant: AurixButtonVariant.ghost,
                onPressed: () =>
                    context.push('${AurixRoutes.research}?tab=news'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Habits left today and the routines, each one tap away.
class _HabitsCard extends ConsumerWidget {
  const _HabitsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final now = ref.watch(goalsClockProvider)();
    final goals = ref.watch(goalsProvider);
    final routines = ref.watch(routinesProvider);
    final due = goals.habits.where((h) => h.on(now)).toList();
    final done = due.where((h) => goals.checked(h.id, now)).length;
    return AurixCard(
      key: const Key('home-habits'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Habits and routines',
                    style: textTheme.titleMedium),
              ),
              if (due.isNotEmpty)
                AurixBadge(
                  key: const Key('home-habits-count'),
                  label: '$done of ${due.length} done',
                  tone: done == due.length
                      ? AurixTone.success
                      : AurixTone.accent,
                ),
            ],
          ),
          const SizedBox(height: AurixSpacing.sm),
          if (goals.habits.isEmpty && routines.isEmpty)
            Text(
              'Build a habit streak or a one-tap morning routine.',
              style: textTheme.bodyMedium
                  ?.copyWith(color: AurixColors.textSecondary),
            ),
          for (final h in due.where((h) => !goals.checked(h.id, now)).take(3))
            Material(
              type: MaterialType.transparency,
              child: CheckboxListTile(
                key: Key('home-habit-${h.id}'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: false,
                title: Text(h.name, style: textTheme.bodyMedium),
                onChanged: (_) =>
                    ref.read(goalsProvider.notifier).toggle(h.id, now),
              ),
            ),
          const SizedBox(height: AurixSpacing.sm),
          Wrap(
            spacing: AurixSpacing.sm,
            runSpacing: AurixSpacing.sm,
            children: [
              for (final r in routines.take(3))
                AurixButton(
                  key: Key('home-routine-${r.id}'),
                  label: r.name,
                  icon: Icons.play_arrow,
                  variant: AurixButtonVariant.secondary,
                  onPressed: () =>
                      context.push('${AurixRoutes.routines}/run/${r.id}'),
                ),
              AurixButton(
                key: const Key('home-open-goals'),
                label: goals.habits.isEmpty ? 'Add a habit' : 'Goals',
                icon: Icons.flag_outlined,
                variant: AurixButtonVariant.ghost,
                onPressed: () => context.push(AurixRoutes.goals),
              ),
              if (routines.isEmpty)
                AurixButton(
                  key: const Key('home-open-routines'),
                  label: 'Routines',
                  icon: Icons.playlist_play,
                  variant: AurixButtonVariant.ghost,
                  onPressed: () => context.push(AurixRoutes.routines),
                ),
            ],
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
