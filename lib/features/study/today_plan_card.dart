import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/study/exams.dart';
import '../../core/study/flashcards.dart' show studyClockProvider;
import '../../core/study/syllabus.dart';
import '../../core/study/today_plan.dart';
import '../../core/widgets/aurix_card.dart';
import 'chapter_quiz.dart';

/// Study → Today's plan: the chapters to study or revise today so every
/// coming exam is covered in time.
class TodayPlanCard extends ConsumerWidget {
  const TodayPlanCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final now = ref.watch(studyClockProvider)();
    final exams = ref.watch(examsProvider);
    final syllabus = ref.watch(syllabusProvider);
    final steps = todayPlan(exams, syllabus, now);
    final secondary =
        textTheme.bodySmall?.copyWith(color: AurixColors.textSecondary);
    final hasComing = upcomingExams(exams, now).isNotEmpty;
    return AurixCard(
      key: const Key('study-today-plan'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Today\'s plan', style: textTheme.titleMedium),
          const SizedBox(height: AurixSpacing.sm),
          if (steps.isEmpty)
            Text(
              !hasComing || syllabus.isEmpty
                  ? 'Add your exam dates and each subject\'s chapters below, '
                      'and AURIX plans what to study each day.'
                  : 'Nothing left to plan: the chapters for your coming '
                      'exams are studied and revised, or no chapters are '
                      'added for them yet.',
              key: const Key('plan-empty'),
              style: secondary,
            )
          else
            for (final s in steps)
              Material(
                type: MaterialType.transparency,
                child: ListTile(
                  key: Key('plan-${s.chapter.id}'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    s.revise ? Icons.replay : Icons.menu_book_outlined,
                    color: s.revise ? AurixColors.success : AurixColors.cyan,
                  ),
                  title: Text(
                      '${s.revise ? 'Revise' : 'Study'} ${s.chapter.name}'),
                  subtitle: Text(
                    '${s.exam.subject} exam ${whenExam(s.exam, now)}',
                    style: secondary?.copyWith(
                      color: s.daysLeft <= 3 ? AurixColors.warning : null,
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        key: Key('plan-quiz-${s.chapter.id}'),
                        tooltip: 'Quiz me',
                        icon: const Icon(Icons.quiz_outlined),
                        onPressed: () =>
                            startChapterQuiz(context, ref, s.chapter),
                      ),
                      IconButton(
                        key: Key('plan-done-${s.chapter.id}'),
                        tooltip: s.revise ? 'Mark revised' : 'Mark studied',
                        icon: const Icon(Icons.check),
                        onPressed: () =>
                            ref.read(syllabusProvider.notifier).setState(
                                  s.chapter.id,
                                  s.revise
                                      ? ChapterState.revised
                                      : ChapterState.done,
                                ),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
