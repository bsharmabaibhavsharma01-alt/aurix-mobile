import 'package:aurix/core/goals/goals.dart';
import 'package:aurix/core/planner/reminders.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_reminders.dart';

// Friday 11 December 2026.
final now = DateTime(2026, 12, 11, 10);

void main() {
  test('Day labels and weekday bits', () {
    expect(dayKey(DateTime(2026, 1, 4)), '2026-01-04');
    final h = Habit(id: 'h', name: 'x', createdAt: now, days: weekdaysOnly);
    expect(h.daysLabel, 'Mon to Fri');
    expect(h.on(DateTime(2026, 12, 12)), isFalse);
    expect(
      Habit(id: 'h', name: 'x', createdAt: now, days: dayBit(1) | dayBit(3))
          .daysLabel,
      'Mon, Wed',
    );
  });

  test('Streaks count only the habit days; today does not break it', () {
    final h = Habit(
      id: 'h',
      name: 'Gym',
      createdAt: DateTime(2026, 12, 1),
      days: weekdaysOnly,
    );
    var s = const GoalsState(checks: {
      'h': {'2026-12-08', '2026-12-09', '2026-12-10'},
    });
    expect(s.streak(h, now), 3);
    s = s.copyWith(checks: {
      'h': {'2026-12-04', '2026-12-07', '2026-12-08', '2026-12-09', '2026-12-10', '2026-12-11'},
    });
    expect(s.streak(h, now), 6, reason: 'the weekend is skipped');
    s = const GoalsState(checks: {
      'h': {'2026-12-10'},
    });
    expect(s.streak(h, now), 1);
    s = const GoalsState(checks: {
      'h': {'2026-12-09'},
    });
    expect(s.streak(h, now), 0);
  });

  test('Habits, ticks, reminders and goals', () async {
    final store = InMemoryGoalStore();
    final rings = FakeReminderScheduler();
    final c = ProviderContainer(
      overrides: [
        goalStoreProvider.overrideWithValue(store),
        goalsClockProvider.overrideWithValue(() => now),
        reminderSchedulerProvider.overrideWithValue(rings),
      ],
    );
    addTearDown(c.dispose);
    final ctrl = c.read(goalsProvider.notifier);
    final read = await ctrl.addHabit('Read', remindAt: 20 * 60);
    expect(rings.scheduled[read.notifyId]!.repeat, RepeatRule.daily);
    expect(rings.scheduled[read.notifyId]!.at, DateTime(2026, 12, 11, 20));

    final gym =
        await ctrl.addHabit('Gym', days: dayBit(1) | dayBit(3), remindAt: 6 * 60);
    expect(rings.scheduled[gym.notifyId + 1]!.at, DateTime(2026, 12, 14, 6));
    expect(rings.scheduled[gym.notifyId + 3]!.at, DateTime(2026, 12, 16, 6));
    expect(rings.scheduled[gym.notifyId + 3]!.repeat, RepeatRule.weekly);

    await ctrl.toggle(read.id, now);
    expect(c.read(goalsProvider).checked(read.id, now), isTrue);
    await ctrl.toggle(read.id, now);
    expect(store.data.checks[read.id], isEmpty);

    await ctrl.updateHabit(gym.copyWith(clearRemind: true));
    expect(rings.scheduled.containsKey(gym.notifyId + 1), isFalse);
    await ctrl.removeHabit(read.id);
    expect(rings.scheduled, isEmpty);
    expect(store.data.habits.single.name, 'Gym');

    final g = await ctrl.addGoal('Score 90%', target: DateTime(2027, 1, 15));
    await ctrl.updateGoal(g.copyWith(progress: 140));
    expect(c.read(goalsProvider).goals.single.progress, 100);
    expect(c.read(goalsProvider).goals.single.done, isTrue);
    await ctrl.removeGoal(g.id);
    expect(store.data.goals, isEmpty);
  });
}
