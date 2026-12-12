import 'package:aurix/core/review/study_report.dart';
import 'package:aurix/core/review/weekly_review.dart';
import 'package:aurix/core/study/exams.dart';
import 'package:aurix/core/study/marks.dart';
import 'package:aurix/core/study/syllabus.dart';
import 'package:flutter_test/flutter_test.dart';

final now = DateTime(2026, 12, 14, 18);

WeekStats _week({List<(String, int)> subjects = const []}) => WeekStats(
      days: lastSevenDays(now),
      tasksDone: const [0, 1, 0, 2, 0, 0, 1],
      focusMinutes: const [0, 25, 50, 0, 0, 25, 45],
      habitTicks: 0,
      habitTarget: 0,
      bestStreak: 0,
      bestHabit: '',
      spent: 0,
      spentWeekBefore: 0,
      overdue: 0,
      subjects: subjects,
    );

void main() {
  test('The report lists the week, marks, syllabus and exams', () {
    final text = studyReport(
      week: _week(subjects: const [('Maths', 100), ('English', 45)]),
      marks: [
        TestMark(
            id: 'a',
            subject: 'Maths',
            got: 42,
            outOf: 50,
            date: DateTime(2026, 12, 10)),
      ],
      target: 90,
      syllabus: const [
        Chapter(
            id: 'c',
            subject: 'Geography',
            name: 'Climate',
            state: ChapterState.revised),
        Chapter(id: 'd', subject: 'Geography', name: 'Soil'),
      ],
      exams: [Exam(id: 'e', subject: 'English', date: DateTime(2027, 1, 4))],
      streak: 3,
      now: now,
    );
    expect(text, startsWith('AURIX study report, 8/12/2026 to 14/12/2026'));
    expect(text, contains('- Focus time: 145 minutes (3-day streak)'));
    expect(text, contains('- Tasks done: 4'));
    expect(text, contains('- Maths: 100 min'));
    expect(text, contains('Marks (target 90%)'));
    expect(text, contains('- Maths: 84.0% over 1 test'));
    expect(text, contains('- Geography: 1/2 chapters studied (50%), 1 revised'));
    expect(text, contains('- English: 4/1/2027 (in 21 days)'));
    expect(text, isNot(contains('Habits')));
  });

  test('Empty parts are left out', () {
    final text = studyReport(
      week: _week(),
      marks: const [],
      target: 90,
      syllabus: const [],
      exams: const [],
      streak: 0,
      now: now,
    );
    expect(text, isNot(contains('Marks')));
    expect(text, isNot(contains('Syllabus')));
    expect(text, isNot(contains('Coming exams')));
    expect(text, isNot(contains('streak')));
  });
}
