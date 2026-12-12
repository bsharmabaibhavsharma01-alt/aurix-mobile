import '../study/exams.dart';
import '../study/marks.dart';
import '../study/syllabus.dart';
import 'weekly_review.dart';

/// A plain-text study report to share with a parent or teacher: the last
/// 7 days, focus by subject, marks, syllabus and coming exams. Worked out
/// on the phone; nothing is sent until the user picks an app to share it.
String studyReport({
  required WeekStats week,
  required List<TestMark> marks,
  required int target,
  required List<Chapter> syllabus,
  required List<Exam> exams,
  required int streak,
  required DateTime now,
}) {
  String d(DateTime x) => '${x.day}/${x.month}/${x.year}';
  final b = StringBuffer()
    ..writeln('AURIX study report, ${d(week.days.first)} to ${d(week.days.last)}')
    ..writeln()
    ..writeln('This week')
    ..writeln('- Focus time: ${week.totalFocus} minutes'
        '${streak > 0 ? ' ($streak-day streak)' : ''}')
    ..writeln('- Tasks done: ${week.totalTasks}');
  if (week.habitTarget > 0) {
    b.writeln('- Habits: ${week.habitPercent}% done');
  }
  if (week.subjects.isNotEmpty) {
    b
      ..writeln()
      ..writeln('Focus by subject');
    for (final (s, m) in week.subjects) {
      b.writeln('- $s: $m min');
    }
  }
  final subs = subjectAverages(marks);
  if (subs.isNotEmpty) {
    final overall = overallPercent(marks)!;
    b
      ..writeln()
      ..writeln('Marks (target $target%)')
      ..writeln('- Overall: ${percentText(overall)}');
    for (final (s, avg, n) in subs) {
      b.writeln('- $s: ${percentText(avg)} over $n test${n == 1 ? '' : 's'}');
    }
  }
  final subjects = syllabusSubjects(syllabus);
  if (subjects.isNotEmpty) {
    b
      ..writeln()
      ..writeln('Syllabus');
    for (final s in subjects) {
      final p = progressOf(syllabus, s);
      b.writeln('- $s: ${p.studied}/${p.total} chapters studied '
          '(${percentOf(p)}%), ${p.revised} revised');
    }
  }
  final coming = upcomingExams(exams, now);
  if (coming.isNotEmpty) {
    b
      ..writeln()
      ..writeln('Coming exams');
    for (final e in coming.take(10)) {
      b.writeln('- ${e.subject}: ${d(e.day)} (${whenExam(e, now)})');
    }
  }
  return b.toString().trimRight();
}
