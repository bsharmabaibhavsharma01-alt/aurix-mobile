import 'package:aurix/core/goals/goals.dart';
import 'package:aurix/core/routines/routines.dart';
import 'package:aurix/core/settings/home_layout.dart';
import 'package:aurix/core/settings/settings_controller.dart';
import 'package:aurix/features/home/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';

final now = DateTime(2026, 12, 11, 10);

void main() {
  test('Saved layouts read back, skip junk and add new cards at the end', () {
    final l = HomeLayout.decode('today,-ai,quick,bogus,today');
    expect(l.order.take(3), [HomeCard.today, HomeCard.ai, HomeCard.quick]);
    expect(l.order.toSet(), HomeCard.values.toSet());
    expect(l.hidden, {HomeCard.ai});
    expect(l.shown, isNot(contains(HomeCard.ai)));
    expect(HomeLayout.decode(l.encode()).encode(), l.encode());
    expect(HomeLayout.decode(null).order, HomeCard.values);
    expect(HomeLayout.decode('').hidden, isEmpty);
  });

  testWidgets('Arrange Home hides, moves and resets cards', (tester) async {
    await pumpScreen(tester, const HomeScreen());
    await tester.pump(const Duration(seconds: 1));
    final container =
        ProviderScope.containerOf(tester.element(find.byType(HomeScreen)));
    expect(find.byKey(const Key('home-today')), findsOneWidget);

    await scrollTo(tester, find.byKey(const Key('home-arrange')));
    await tester.tap(find.byKey(const Key('home-arrange')));
    await settle(tester);
    expect(find.byKey(const Key('arrange-home')), findsOneWidget);

    await tester.tap(find.byKey(const Key('arrange-show-ai')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('arrange-up-today')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('arrange-up-today')));
    await tester.pump();
    final layout = container.read(homeLayoutProvider);
    expect(layout.hidden, {HomeCard.ai});
    expect(layout.order.indexOf(HomeCard.today), 1);
    expect(
      container.read(sharedPreferencesProvider).getString('home.layout'),
      startsWith('quick,today,-ai'),
    );

    // Close the sheet and look at Home.
    await tester.tapAt(const Offset(20, 20));
    await settle(tester);
    expect(find.byKey(const Key('home-ai')), findsNothing);

    await scrollTo(tester, find.byKey(const Key('home-arrange')));
    await tester.tap(find.byKey(const Key('home-arrange')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('arrange-reset')));
    await tester.pump();
    expect(container.read(homeLayoutProvider).hidden, isEmpty);
    expect(container.read(homeLayoutProvider).order, HomeCard.values);
  });

  testWidgets('Habits card ticks a habit and runs a routine', (tester) async {
    final goals = InMemoryGoalStore();
    await pumpScreen(
      tester,
      const HomeScreen(),
      goals: goals,
      extra: [goalsClockProvider.overrideWithValue(() => now)],
    );
    await tester.pump(const Duration(seconds: 1));
    final container =
        ProviderScope.containerOf(tester.element(find.byType(HomeScreen)));
    await tester.runAsync(() async {
      await container.read(goalsProvider.notifier).addHabit('Read 20 pages');
      await container.read(routinesProvider.notifier).add(
        'Morning',
        const [RoutineStep(StepKind.say, 'Hi')],
      );
    });
    await tester.pump();
    await scrollTo(tester, find.byKey(const Key('home-habits')));
    expect(find.text('0 of 1 done'), findsOneWidget);
    final id = goals.data.habits.single.id;
    await tester.tap(find.byKey(Key('home-habit-$id')));
    await settle(tester);
    expect(find.text('1 of 1 done'), findsOneWidget);
    expect(
      find.byWidgetPredicate((w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('home-routine-')),
      findsOneWidget,
    );
  });
}
