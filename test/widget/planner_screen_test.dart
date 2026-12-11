import 'package:aurix/core/planner/planner.dart';
import 'package:aurix/features/home/home_screen.dart';
import 'package:aurix/features/planner/planner_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/fake_reminders.dart';

final now = DateTime(2026, 12, 11, 10);

ProviderContainer containerOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(PlannerScreen)));

void main() {
  testWidgets('Add a task, tick it done, and find it under Done',
      (tester) async {
    final store = InMemoryPlannerStore();
    await pumpScreen(
      tester,
      const PlannerScreen(),
      planner: store,
      extra: [plannerClockProvider.overrideWithValue(() => now)],
    );
    await settle(tester);
    expect(find.byKey(const Key('planner-empty')), findsOneWidget);

    await tester.tap(find.byKey(const Key('planner-add')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('plan-save')));
    await settle(tester);
    expect(find.byKey(const Key('plan-error')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('plan-title')), 'Buy pens');
    await tester.tap(find.byKey(const Key('plan-important')));
    await tester.tap(find.byKey(const Key('plan-save')));
    await settle(tester);
    expect(find.text('Buy pens'), findsOneWidget);
    expect(store.items.single.important, isTrue);

    final id = store.items.single.id;
    await tester.tap(find.byKey(Key('plan-done-$id')));
    await settle(tester);
    expect(find.text('Buy pens'), findsNothing);
    await tester.tap(find.byKey(const Key('planner-tab-done')));
    await settle(tester);
    expect(find.text('Buy pens'), findsOneWidget);
    await tester.tap(find.byKey(const Key('planner-clear-done')));
    await settle(tester);
    expect(store.items, isEmpty);
  });

  testWidgets('A reminder needs a time; edit and swipe to delete with undo',
      (tester) async {
    final rings = FakeReminderScheduler();
    final store = InMemoryPlannerStore([
      PlanItem(
        id: 'r1',
        title: 'Call Ma',
        createdAt: now,
        kind: PlanKind.reminder,
        due: DateTime(2026, 12, 11, 17),
        hasTime: true,
        notifyId: 7,
      ),
    ]);
    await pumpScreen(
      tester,
      const PlannerScreen(),
      planner: store,
      reminders: rings,
      extra: [plannerClockProvider.overrideWithValue(() => now)],
    );
    await settle(tester);
    expect(find.text('Today, 5:00 PM'), findsOneWidget);

    await tester.tap(find.byKey(const Key('planner-add')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('plan-kind-reminder')));
    await tester.enterText(find.byKey(const Key('plan-title')), 'Read');
    await tester.tap(find.byKey(const Key('plan-save')));
    await settle(tester);
    expect(find.textContaining('Pick a time'), findsOneWidget);
    Navigator.of(tester.element(find.byKey(const Key('plan-editor')))).pop();
    await settle(tester);

    await tester.tap(find.text('Call Ma'));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('plan-title')), 'Call Nani');
    await tester.tap(find.byKey(const Key('plan-save')));
    await settle(tester);
    expect(find.text('Call Nani'), findsOneWidget);
    expect(rings.scheduled[7]!.title, 'Call Nani');

    await tester.drag(find.text('Call Nani'), const Offset(-600, 0));
    await settle(tester);
    expect(store.items, isEmpty);
    tester.widget<SnackBarAction>(find.byType(SnackBarAction)).onPressed();
    await settle(tester);
    expect(store.items.single.title, 'Call Nani');
  });

  testWidgets('Calendar shows the month, dots and the day list',
      (tester) async {
    final store = InMemoryPlannerStore([
      PlanItem(
        id: 'a',
        title: 'Maths preboard',
        createdAt: now,
        due: DateTime(2027, 1, 4),
      ),
    ]);
    await pumpScreen(
      tester,
      const PlannerScreen(),
      planner: store,
      extra: [plannerClockProvider.overrideWithValue(() => now)],
    );
    await settle(tester);
    await tester.tap(find.byKey(const Key('planner-tab-calendar')));
    await settle(tester);
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.byKey(const Key('calendar-empty')), findsOneWidget);
    await tester.tap(find.byKey(const Key('calendar-next')));
    await settle(tester);
    expect(find.text('January 2027'), findsOneWidget);
    await tester.tap(find.byKey(const Key('calendar-day-4')));
    await settle(tester);
    expect(find.text('Maths preboard'), findsOneWidget);
    await tester.tap(find.byKey(const Key('calendar-prev')));
    await settle(tester);
    expect(find.text('December 2026'), findsOneWidget);
  });

  testWidgets('Upcoming lists later items', (tester) async {
    final store = InMemoryPlannerStore([
      PlanItem(
        id: 'a',
        title: 'Science project',
        createdAt: now,
        due: DateTime(2026, 12, 15),
      ),
    ]);
    await pumpScreen(
      tester,
      const PlannerScreen(),
      planner: store,
      extra: [plannerClockProvider.overrideWithValue(() => now)],
    );
    await settle(tester);
    expect(find.text('Science project'), findsNothing);
    await tester.tap(find.byKey(const Key('planner-tab-upcoming')));
    await settle(tester);
    expect(find.text('Science project'), findsOneWidget);
  });

  testWidgets('Home shows today\'s items and opens News', (tester) async {
    final store = InMemoryPlannerStore([
      PlanItem(
        id: 'a',
        title: 'Call Ma',
        createdAt: now,
        kind: PlanKind.reminder,
        due: DateTime(2026, 12, 11, 17),
        hasTime: true,
      ),
      PlanItem(
          id: 'b',
          title: 'Old task',
          createdAt: now,
          due: DateTime(2026, 12, 9)),
    ]);
    await pumpScreen(
      tester,
      const HomeScreen(),
      planner: store,
      extra: [plannerClockProvider.overrideWithValue(() => now)],
    );
    await tester.pump(const Duration(seconds: 1));
    await scrollTo(tester, find.byKey(const Key('home-today')));
    expect(find.text('2 items'), findsOneWidget);
    expect(find.text('Call Ma'), findsOneWidget);
    expect(find.text('5:00 PM'), findsOneWidget);
  });
}
