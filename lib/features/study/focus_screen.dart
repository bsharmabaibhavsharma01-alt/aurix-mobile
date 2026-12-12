import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/study/flashcards.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/study/exams.dart';
import '../../core/study/focus_timer.dart';
import '../../core/study/study_streak.dart';
import '../../core/study/subject_time.dart';
import '../../core/study/timetable.dart';
import '../../core/widgets/aurix_background.dart';
import '../../core/widgets/aurix_button.dart';

String mmss(Duration d) {
  final m = d.inMinutes.toString().padLeft(2, '0');
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return '$m:$s';
}

/// Pomodoro focus timer.
class FocusScreen extends ConsumerStatefulWidget {
  const FocusScreen({super.key});

  @override
  ConsumerState<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends ConsumerState<FocusScreen> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      ref.read(focusTimerProvider.notifier).tick();
      setState(() {});
    });
  }

  Future<void> _otherSubject() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('What are you studying?'),
        content: TextField(
          key: const Key('focus-subject-field'),
          controller: controller,
          autofocus: true,
          maxLength: 40,
          decoration: const InputDecoration(hintText: 'e.g. Geography'),
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('focus-subject-save'),
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Use'),
          ),
        ],
      ),
    );
    // The dialog may still be closing, so the controller is left to be
    // collected rather than disposed here.
    if (name != null && name.trim().isNotEmpty) {
      await ref.read(focusTimerProvider.notifier).setSubject(name);
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final timer = ref.watch(focusTimerProvider);
    final control = ref.read(focusTimerProvider.notifier);
    final now = ref.watch(studyClockProvider)();
    final textTheme = Theme.of(context).textTheme;
    final left = timer.left(now);
    final total = Duration(
      minutes: timer.phase == FocusPhase.rest
          ? timer.restMinutes
          : timer.focusMinutes,
    );
    final progress =
        total.inSeconds == 0 ? 0.0 : 1 - left.inSeconds / total.inSeconds;
    final rest = timer.phase == FocusPhase.rest;
    final subjects = studySubjects(
      ref.watch(examsProvider),
      ref.watch(timetableProvider),
      now,
    );
    final todaySubjects =
        subjectMinutes(ref.watch(sharedPreferencesProvider), [now]);

    return Scaffold(
      key: const Key('screen-focus'),
      appBar: AppBar(
        backgroundColor: AurixColors.background,
        surfaceTintColor: Colors.transparent,
        title: const Text('Focus timer'),
      ),
      body: AurixBackground(
        child: ListView(
          padding: const EdgeInsets.all(AurixSpacing.xl),
          children: [
            Text(
              switch (timer.phase) {
                FocusPhase.idle => 'Ready to focus',
                FocusPhase.focus => timer.paused ? 'Paused' : 'Focus',
                FocusPhase.rest => timer.paused ? 'Paused' : 'Break',
              },
              key: const Key('focus-phase'),
              textAlign: TextAlign.center,
              style: textTheme.titleLarge?.copyWith(
                color: rest ? AurixColors.success : AurixColors.cyan,
              ),
            ),
            const SizedBox(height: AurixSpacing.xl),
            Center(
              child: SizedBox(
                width: 220,
                height: 220,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: progress.clamp(0, 1),
                      strokeWidth: 10,
                      backgroundColor: AurixColors.surfaceHigh,
                      color: rest ? AurixColors.success : AurixColors.purple,
                    ),
                    Center(
                      child: Text(
                        mmss(left),
                        key: const Key('focus-time'),
                        style: textTheme.displaySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AurixSpacing.xl),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AurixButton(
                  key: const Key('focus-start'),
                  label: timer.running
                      ? 'Pause'
                      : (timer.paused ? 'Resume' : 'Start'),
                  icon: timer.running ? Icons.pause : Icons.play_arrow,
                  onPressed: timer.running ? control.pause : control.start,
                ),
                const SizedBox(width: AurixSpacing.md),
                AurixButton(
                  key: const Key('focus-skip'),
                  label: rest ? 'Skip break' : 'Skip',
                  icon: Icons.skip_next,
                  variant: AurixButtonVariant.secondary,
                  onPressed:
                      timer.phase == FocusPhase.idle ? null : control.skip,
                ),
              ],
            ),
            Center(
              child: TextButton(
                key: const Key('focus-reset'),
                onPressed:
                    timer.phase == FocusPhase.idle ? null : control.reset,
                child: const Text('Reset'),
              ),
            ),
            const SizedBox(height: AurixSpacing.lg),
            Text('Studying', style: textTheme.titleSmall),
            Wrap(
              spacing: AurixSpacing.sm,
              children: [
                ChoiceChip(
                  key: const Key('focus-subject-none'),
                  label: const Text('Anything'),
                  selected: timer.subject == null,
                  onSelected: timer.running
                      ? null
                      : (_) => control.setSubject(null),
                ),
                for (final name in {
                  ...subjects,
                  if (timer.subject != null) timer.subject!,
                })
                  ChoiceChip(
                    key: Key('focus-subject-$name'),
                    label: Text(name),
                    selected: timer.subject == name,
                    onSelected: timer.running
                        ? null
                        : (_) => control.setSubject(name),
                  ),
                ActionChip(
                  key: const Key('focus-subject-other'),
                  avatar: const Icon(Icons.add, size: 16),
                  label: const Text('Other'),
                  onPressed: timer.running ? null : _otherSubject,
                ),
              ],
            ),
            const SizedBox(height: AurixSpacing.sm),
            Text('Focus length', style: textTheme.titleSmall),
            Wrap(
              spacing: AurixSpacing.sm,
              children: [
                for (final m in const [15, 25, 45, 60])
                  ChoiceChip(
                    key: Key('focus-len-$m'),
                    label: Text('$m min'),
                    selected: timer.focusMinutes == m,
                    onSelected: timer.running
                        ? null
                        : (_) => control.setLengths(focus: m),
                  ),
              ],
            ),
            const SizedBox(height: AurixSpacing.sm),
            Text('Break length', style: textTheme.titleSmall),
            Wrap(
              spacing: AurixSpacing.sm,
              children: [
                for (final m in const [5, 10, 15])
                  ChoiceChip(
                    key: Key('focus-rest-$m'),
                    label: Text('$m min'),
                    selected: timer.restMinutes == m,
                    onSelected: timer.running
                        ? null
                        : (_) => control.setLengths(rest: m),
                  ),
              ],
            ),
            const SizedBox(height: AurixSpacing.sm),
            Text('Daily goal', style: textTheme.titleSmall),
            Wrap(
              spacing: AurixSpacing.sm,
              children: [
                for (final m in const [30, 60, 90, 120, 180])
                  ChoiceChip(
                    key: Key('focus-goal-$m'),
                    label: Text(m < 60 ? '$m min' : '${m ~/ 60}${m % 60 == 0 ? '' : '.5'} h'),
                    selected: ref.watch(dailyStudyGoalProvider) == m,
                    onSelected: (_) =>
                        ref.read(dailyStudyGoalProvider.notifier).set(m),
                  ),
              ],
            ),
            const SizedBox(height: AurixSpacing.xl),
            Text(
              timer.sessionsToday == 0
                  ? 'No focus sessions yet today.'
                  : 'Today: ${timer.sessionsToday} '
                      'session${timer.sessionsToday == 1 ? '' : 's'}, '
                      '${timer.minutesToday} minutes of focus.',
              key: const Key('focus-today'),
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: AurixColors.textSecondary,
              ),
            ),
            if (todaySubjects.isNotEmpty)
              Text(
                todaySubjects.map((e) => '${e.$1} ${e.$2} min').join(' · '),
                key: const Key('focus-today-subjects'),
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(
                  color: AurixColors.textSecondary,
                ),
              ),
            const SizedBox(height: AurixSpacing.sm),
            Text(
              'AURIX rings when time is up, even if you leave the app.',
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(
                color: AurixColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
