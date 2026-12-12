import 'dart:math';

import 'exams.dart';
import 'syllabus.dart';

/// One thing to study today: a chapter, and why (which exam, how soon).
class PlanStep {
  const PlanStep({
    required this.chapter,
    required this.exam,
    required this.daysLeft,
    required this.revise,
  });

  final Chapter chapter;
  final Exam exam;
  final int daysLeft;

  /// True when the chapter is studied and only needs revising.
  final bool revise;
}

/// What to study today so every coming exam's chapters get done in time.
///
/// For each exam within [horizonDays], the chapters not started are spread
/// over the study days left (exam days are not study days); once all are
/// studied, chapters not yet revised are spread the same way. The nearest
/// exam comes first, and no more than [maxSteps] are suggested.
List<PlanStep> todayPlan(
  List<Exam> exams,
  List<Chapter> syllabus,
  DateTime now, {
  int horizonDays = 45,
  int maxSteps = 6,
}) {
  final coming = [
    for (final e in upcomingExams(exams, now))
      if (daysUntil(e, now) <= horizonDays && daysUntil(e, now) > 0) e,
  ];
  final examDays = {for (final e in upcomingExams(exams, now)) e.day};
  final today = DateTime(now.year, now.month, now.day);
  final steps = <PlanStep>[];
  final used = <String>{};
  for (final e in coming) {
    // Study days from today up to the day before the exam.
    var studyDays = 0;
    for (var d = today; d.isBefore(e.day); d = DateTime(d.year, d.month, d.day + 1)) {
      if (!examDays.contains(d)) studyDays++;
    }
    if (studyDays == 0) continue;
    final mine = [
      for (final c in syllabus)
        if (c.subject.toLowerCase() == e.subject.toLowerCase() &&
            !used.contains(c.id))
          c,
    ];
    final todo = [for (final c in mine) if (c.state == ChapterState.todo) c];
    final toRevise = [for (final c in mine) if (c.state == ChapterState.done) c];
    final pool = todo.isNotEmpty ? todo : toRevise;
    if (pool.isEmpty) continue;
    final perDay = max(1, (pool.length / studyDays).ceil());
    for (final c in pool.take(perDay)) {
      used.add(c.id);
      steps.add(PlanStep(
        chapter: c,
        exam: e,
        daysLeft: daysUntil(e, now),
        revise: c.state == ChapterState.done,
      ));
    }
  }
  return steps.take(maxSteps).toList();
}

/// "aaj kya padhu", "what should I study today", "study plan for today".
bool asksTodayPlan(String message) => RegExp(
        r'\b(aaj|today|abhi)\b.*\b(kya padh|kya padhu|kya padhna|study|padhai)\b|\bwhat should i (study|revise)\b|\bstudy plan\b|\bkya padhu\b',
        caseSensitive: false)
    .hasMatch(message);
