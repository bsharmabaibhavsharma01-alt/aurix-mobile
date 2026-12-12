import 'package:aurix/core/goals/goals.dart';
import 'package:aurix/core/planner/planner.dart';
import 'package:aurix/core/study/exams.dart';
import 'package:aurix/core/study/homework.dart';
import 'package:aurix/core/study/study_streak.dart';
import 'package:aurix/core/study/syllabus.dart';
import 'package:aurix/core/study/today_plan.dart';
import 'package:aurix/core/widgets_home/home_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final now = DateTime(2026, 12, 14, 18);

Future<SharedPreferences> _prefs(List<int> daysAgoWithStudy) async {
  SharedPreferences.setMockInitialValues({
    for (final d in daysAgoWithStudy)
      'study.minutes.${DateTime(2026, 12, 14 - d).year}-12-${14 - d}': 25,
  });
  return SharedPreferences.getInstance();
}

void main() {
  test('Streak counts days in a row, kept alive until today is over',
      () async {
    expect(studyStreak(await _prefs([0, 1, 2, 4]), now), 3);
    expect(studyStreak(await _prefs([1, 2]), now), 2,
        reason: 'today has not ended yet');
    expect(studyStreak(await _prefs([2, 3]), now), 0);
    expect(bestStreak(await _prefs([0, 5, 6, 7, 8]), now), 4);
    expect(studyStreak(await _prefs([]), now), 0);
  });

  test('Streak questions, but not habit streaks', () {
    expect(asksStreak('mera study streak kitna hai'), isTrue);
    expect(asksStreak('kitne din se padh raha hoon'), isTrue);
    expect(asksStreak('reading habit streak'), isFalse);
    expect(asksStreak('make a plan'), isFalse);
  });

  test('The widget gets one study line, inside five lines', () {
    final plan = todayPlan(
      [Exam(id: 'g', subject: 'Geography', date: DateTime(2026, 12, 18))],
      const [
        Chapter(id: 'a', subject: 'Geography', name: 'Climate'),
      ],
      now,
    );
    final hw = PlanItem(
      id: 'h',
      title: 'Maths homework',
      createdAt: now,
      notes: homeworkNotes('Maths'),
      due: DateTime(2026, 12, 15),
    );
    final line = studyWidgetLine(plan: plan, planner: [hw], now: now);
    expect(line, '🎯 Study Climate · 📚 1 homework due');
    expect(studyWidgetLine(plan: const [], planner: const [], now: now),
        isNull);
    final tasks = [
      for (var i = 0; i < 6; i++)
        PlanItem(id: '$i', title: 'Task $i', createdAt: now, due: now),
    ];
    final s = widgetSummary(
      planner: tasks,
      events: const [],
      goals: const GoalsState(),
      now: now,
      studyLine: line,
    );
    expect(s.lines, hasLength(6), reason: '4 tasks, +2 more, study line');
    expect(s.lines.last, line);
  });
}
