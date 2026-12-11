import 'package:aurix/core/goals/goals.dart';
import 'package:aurix/features/goals/goals_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';

final now = DateTime(2026, 12, 11, 10);

void main() {
  testWidgets('Add a habit, tick today, see the streak; add a goal',
      (tester) async {
    final store = InMemoryGoalStore();
    await pumpScreen(
      tester,
      const GoalsScreen(),
      goals: store,
      extra: [goalsClockProvider.overrideWithValue(() => now)],
    );
    await settle(tester);
    expect(find.byKey(const Key('goals-empty')), findsOneWidget);

    await tester.tap(find.byKey(const Key('goals-add')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('habit-name')), 'Read 20 pages');
    await tester.tap(find.byKey(const Key('habit-save')));
    await settle(tester);
    final id = store.data.habits.single.id;
    expect(find.text('Today: 0 of 1 done'), findsOneWidget);

    await tester.tap(find.byKey(Key('habit-$id-day-0')));
    await settle(tester);
    expect(find.text('Today: 1 of 1 done'), findsOneWidget);
    expect(find.textContaining('🔥 1 day streak'), findsOneWidget);

    await tester.tap(find.byKey(const Key('goals-mode')).last);
    await tester.tap(find.text('Goals'));
    await settle(tester);
    await tester.tap(find.byKey(const Key('goals-add')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('goal-title')), 'Score 90%');
    await tester.tap(find.byKey(const Key('goal-save')));
    await settle(tester);
    expect(find.text('Score 90%'), findsOneWidget);
    expect(find.text('0%'), findsOneWidget);

    final goalId = store.data.goals.single.id;
    await tester.tap(find.byKey(Key('goal-delete-$goalId')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('gate-confirm')));
    await settle(tester);
    expect(store.data.goals, isEmpty);
  });
}
