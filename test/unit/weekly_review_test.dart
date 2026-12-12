import 'package:aurix/core/goals/goals.dart';
import 'package:aurix/core/money/money.dart';
import 'package:aurix/core/planner/planner.dart';
import 'package:aurix/core/review/weekly_review.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Saturday 12 December 2026.
final now = DateTime(2026, 12, 12, 20);

void main() {
  test('Counts the last 7 days from planner, focus, habits and money',
      () async {
    SharedPreferences.setMockInitialValues({
      'study.minutes.2026-12-12': 50,
      'study.minutes.2026-12-10': 25,
      'study.minutes.2026-12-01': 999, // too old
    });
    final prefs = await SharedPreferences.getInstance();
    PlanItem done(String id, DateTime at) => PlanItem(
        id: id, title: id, createdAt: at, done: true, doneAt: at);
    final h = Habit(id: 'h', name: 'Read', createdAt: DateTime(2026, 12, 1));
    final s = weekStats(
      planner: [
        done('a', DateTime(2026, 12, 12, 9)),
        done('b', DateTime(2026, 12, 12, 11)),
        done('c', DateTime(2026, 12, 8, 9)),
        done('old', DateTime(2026, 12, 1)),
        PlanItem(
          id: 'late',
          title: 'late',
          createdAt: now,
          due: DateTime(2026, 12, 11, 9),
          hasTime: true,
        ),
      ],
      goals: GoalsState(habits: [h], checks: {
        'h': {'2026-12-11', '2026-12-12', '2026-12-10'},
      }),
      money: [
        MoneyItem(id: 'm1', paise: 30000, category: MoneyCategory.food,
            at: DateTime(2026, 12, 11)),
        MoneyItem(id: 'm2', paise: 50000, category: MoneyCategory.food,
            at: DateTime(2026, 12, 3)),
        MoneyItem(id: 'm3', paise: 90000, earned: true,
            category: MoneyCategory.income, at: DateTime(2026, 12, 11)),
      ],
      prefs: prefs,
      now: now,
    );
    expect(s.days.first, DateTime(2026, 12, 6));
    expect(s.tasksDone.last, 2);
    expect(s.totalTasks, 3);
    expect(s.totalFocus, 75);
    expect((s.habitTicks, s.habitTarget, s.habitPercent), (3, 7, 43));
    expect(s.bestStreak, 3);
    expect(s.spent, 30000);
    expect(s.spentWeekBefore, 50000);
    expect(s.overdue, 1);

    final lines = weekHighlights(s);
    expect(lines.first, '3 tasks done; best day Sat.');
    expect(lines, contains('75 minutes of focus.'));
    expect(lines.join(' '), contains('₹200 less than the week before'));
    expect(lines.join(' '), contains('1 overdue item'));
    expect(s.forAi(), isNot(contains('late')), reason: 'no task names');
  });

  test('An empty week still reads well', () async {
    SharedPreferences.setMockInitialValues({});
    final s = weekStats(
      planner: const [],
      goals: const GoalsState(),
      money: const [],
      prefs: await SharedPreferences.getInstance(),
      now: now,
    );
    expect(weekHighlights(s), ['No tasks ticked off this week yet.']);
    expect(s.habitPercent, 0);
  });
}
