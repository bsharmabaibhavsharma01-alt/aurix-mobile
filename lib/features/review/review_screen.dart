import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/phone/phone_actions.dart';
import '../../core/planner/planner.dart';
import '../../core/review/study_report.dart';
import '../../core/review/weekly_review.dart';
import '../../core/study/exams.dart';
import '../../core/study/marks.dart';
import '../../core/study/study_streak.dart';
import '../../core/study/syllabus.dart';
import '../../core/settings/app_language.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/study/ai_study.dart' show StudyAiException;
import '../../core/widgets/aurix_background.dart';

const _dayNames = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

/// More → Weekly review: the last 7 days in numbers, and tips for next
/// week from the AI (only the numbers are sent).
class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({super.key});

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  String? _tips;
  String? _error;
  bool _loading = false;

  Future<void> _askTips(WeekStats s) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final language = switch (ref.read(settingsProvider).language) {
      AppLanguage.hindi => 'Reply in Hindi (Devanagari).',
      AppLanguage.hinglish => 'Reply in Hinglish (Roman letters).',
      AppLanguage.english => 'Reply in simple English.',
    };
    try {
      final tips = await ref.read(weekTipsProvider)(s, language);
      if (mounted) setState(() => _tips = tips);
    } on StudyAiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not get tips. Check the internet.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _share(WeekStats s) async {
    final now = ref.read(plannerClockProvider)();
    final report = studyReport(
      week: s,
      marks: ref.read(marksProvider),
      target: ref.read(marksTargetProvider),
      syllabus: ref.read(syllabusProvider),
      exams: ref.read(examsProvider),
      streak: studyStreak(ref.read(sharedPreferencesProvider), now),
      now: now,
    );
    await shareSafely(context, ref, report, subject: 'AURIX study report');
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(weekStatsProvider);
    final textTheme = Theme.of(context).textTheme;
    final secondary =
        textTheme.bodySmall?.copyWith(color: AurixColors.textSecondary);
    final maxBar = [
      ...s.tasksDone,
      ...s.focusMinutes.map((m) => (m / 25).ceil()),
      1,
    ].reduce((a, b) => a > b ? a : b);

    Widget stat(String key, String value, String label) => Expanded(
          child: Column(
            children: [
              Text(value, key: Key(key), style: textTheme.titleLarge),
              Text(label, style: secondary, textAlign: TextAlign.center),
            ],
          ),
        );

    return Scaffold(
      key: const Key('screen-review'),
      appBar: AppBar(
        backgroundColor: AurixColors.background,
        surfaceTintColor: Colors.transparent,
        title: const Text('Weekly review'),
      ),
      body: AurixBackground(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Last 7 days', style: secondary),
            const SizedBox(height: AurixSpacing.sm),
            Card(
              color: AurixColors.surface,
              child: Padding(
                padding: const EdgeInsets.all(AurixSpacing.md),
                child: Row(
                  children: [
                    stat('review-tasks', '${s.totalTasks}', 'tasks done'),
                    stat('review-focus', '${s.totalFocus}', 'focus min'),
                    stat('review-habits', '${s.habitPercent}%', 'habits'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AurixSpacing.md),
            // Tasks (purple) and focus sessions (cyan) per day.
            SizedBox(
              height: 120,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Container(
                                width: 8,
                                height: 80 * s.tasksDone[i] / maxBar + 2,
                                color: AurixColors.purple,
                              ),
                              const SizedBox(width: 3),
                              Container(
                                width: 8,
                                height: 80 *
                                        (s.focusMinutes[i] / 25).ceil() /
                                        maxBar +
                                    2,
                                color: AurixColors.cyan,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(_dayNames[s.days[i].weekday - 1],
                              style: secondary),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Text('Purple: tasks done · Cyan: focus sessions',
                style: secondary, textAlign: TextAlign.center),
            if (s.subjects.isNotEmpty) ...[
              const SizedBox(height: AurixSpacing.lg),
              Text('Focus by subject', style: textTheme.titleSmall),
              const SizedBox(height: AurixSpacing.xs),
              for (final (name, minutes) in s.subjects.take(6))
                Padding(
                  key: Key('review-subject-$name'),
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      SizedBox(
                          width: 96,
                          child: Text(name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodyMedium)),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: minutes / s.subjects.first.$2,
                            minHeight: 8,
                            backgroundColor: AurixColors.surfaceHigh,
                            color: AurixColors.cyan,
                          ),
                        ),
                      ),
                      const SizedBox(width: AurixSpacing.sm),
                      Text('$minutes min', style: secondary),
                    ],
                  ),
                ),
            ],
            const SizedBox(height: AurixSpacing.lg),
            for (final line in weekHighlights(s))
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('• $line', style: textTheme.bodyMedium),
              ),
            const SizedBox(height: AurixSpacing.lg),
            if (_tips != null)
              Card(
                key: const Key('review-tips'),
                color: AurixColors.surface,
                child: Padding(
                  padding: const EdgeInsets.all(AurixSpacing.md),
                  child: Text(_tips!, style: textTheme.bodyMedium),
                ),
              ),
            if (_error != null)
              Text(_error!,
                  key: const Key('review-error'),
                  style: textTheme.bodySmall
                      ?.copyWith(color: AurixColors.warning)),
            const SizedBox(height: AurixSpacing.sm),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                key: const Key('review-ask'),
                onPressed: _loading ? null : () => _askTips(s),
                icon: _loading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.tips_and_updates_outlined),
                label: const Text('Tips for next week'),
              ),
            ),
            const SizedBox(height: AurixSpacing.sm),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                key: const Key('review-share'),
                onPressed: () => _share(s),
                icon: const Icon(Icons.ios_share),
                label: const Text('Share study report'),
              ),
            ),
            const SizedBox(height: 4),
            Text(
                'Only these numbers and subject names are sent to the AI, '
                'no task names.',
                style: secondary),
          ],
        ),
      ),
    );
  }
}
