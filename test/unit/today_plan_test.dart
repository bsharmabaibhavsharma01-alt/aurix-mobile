import 'package:aurix/core/study/exams.dart';
import 'package:aurix/core/study/syllabus.dart';
import 'package:aurix/core/study/today_plan.dart';
import 'package:flutter_test/flutter_test.dart';

final now = DateTime(2026, 12, 28, 9);

Chapter _c(String id, String subject, [ChapterState s = ChapterState.todo]) =>
    Chapter(id: id, subject: subject, name: id, state: s);

void main() {
  test('Chapters left are spread over the study days, nearest exam first',
      () {
    final exams = [
      Exam(id: 'g', subject: 'Geography', date: DateTime(2026, 12, 31)),
      Exam(id: 'h', subject: 'History', date: DateTime(2027, 1, 20)),
    ];
    final syllabus = [
      for (var i = 1; i <= 5; i++) _c('G$i', 'Geography'),
      _c('H1', 'History'),
      _c('H2', 'History', ChapterState.done),
    ];
    final plan = todayPlan(exams, syllabus, now);
    // 5 Geography chapters over 3 study days (28, 29, 30) → 2 today.
    expect(plan.map((s) => s.chapter.id), ['G1', 'G2', 'H1']);
    expect(plan.first.daysLeft, 3);
    expect(plan.any((s) => s.revise), isFalse);
  });

  test('Once all are studied, revising is planned; exam days are skipped',
      () {
    final exams = [
      Exam(id: 'g', subject: 'Geography', date: DateTime(2026, 12, 30)),
      Exam(id: 'e', subject: 'English', date: DateTime(2026, 12, 29)),
    ];
    final syllabus = [
      _c('G1', 'Geography', ChapterState.done),
      _c('G2', 'Geography', ChapterState.done),
      _c('G3', 'Geography', ChapterState.revised),
      _c('E1', 'English', ChapterState.revised),
    ];
    final plan = todayPlan(exams, syllabus, now);
    // Geography: one study day (28th; the 29th is the English exam).
    expect(plan.map((s) => (s.chapter.id, s.revise)),
        [('G1', true), ('G2', true)]);
  });

  test('Nothing to plan without exams, chapters, or on the exam day', () {
    expect(todayPlan(const [], [_c('A', 'Maths')], now), isEmpty);
    final today = [Exam(id: 'm', subject: 'Maths', date: DateTime(2026, 12, 28))];
    expect(todayPlan(today, [_c('A', 'Maths')], now), isEmpty);
    final far = [Exam(id: 'm', subject: 'Maths', date: DateTime(2027, 6, 1))];
    expect(todayPlan(far, [_c('A', 'Maths')], now), isEmpty,
        reason: 'more than 45 days away');
  });

  test('Chapters studied 3+ days ago come back for one revision', () {
    final exams = [
      Exam(id: 'g', subject: 'Geography', date: DateTime(2027, 1, 20)),
    ];
    Chapter done(String id, int daysAgo) => Chapter(
          id: id,
          subject: 'Geography',
          name: id,
          state: ChapterState.done,
          studiedAt: DateTime(2026, 12, 28 - daysAgo, 17),
        );
    final syllabus = [
      _c('New1', 'Geography'),
      done('Old5', 5),
      done('Old3', 3),
      done('Old9', 9),
      done('Fresh', 1),
    ];
    final plan = todayPlan(exams, syllabus, now);
    expect(plan.map((s) => (s.chapter.id, s.revise)),
        [('New1', false), ('Old9', true), ('Old5', true)],
        reason: 'two oldest; yesterday\'s chapter waits');
  });

  test('Today plan questions', () {
    expect(asksTodayPlan('aaj kya padhu?'), isTrue);
    expect(asksTodayPlan('What should I study today'), isTrue);
    expect(asksTodayPlan('make my study plan'), isTrue);
    expect(asksTodayPlan('aaj mausam kaisa hai'), isFalse);
  });
}
