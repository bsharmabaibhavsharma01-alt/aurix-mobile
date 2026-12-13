import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/planner/planner.dart';
import 'package:aurix/core/study/exams.dart';
import 'package:aurix/core/study/flashcards.dart';
import 'package:aurix/features/chat/chat_controller.dart';
import 'package:aurix/features/chat/chat_screen.dart';
import 'package:aurix/features/study/study_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/fake_ai.dart';

final now = DateTime(2026, 12, 28, 9);
const _saved =
    '[{"id":"e1","subject":"English","date":"2027-01-04T00:00:00.000"},'
    '{"id":"e2","subject":"Hindi","date":"2027-01-06T00:00:00.000"}]';

Future<void> _flush(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  testWidgets('Exams show a countdown and the plan goes into Planner once',
      (tester) async {
    final planner = InMemoryPlannerStore();
    await pumpScreen(
      tester,
      const StudyScreen(),
      planner: planner,
      prefs: {...onboardedPrefs, 'exams.v1': _saved},
      extra: [
        studyClockProvider.overrideWithValue(() => now),
        plannerClockProvider.overrideWithValue(() => now),
      ],
    );
    await settle(tester);
    await scrollTo(tester, find.byKey(const Key('exam-plan')));
    expect(find.text('English'), findsOneWidget);
    expect(find.textContaining('in 7 days'), findsOneWidget);

    await tester.tap(find.byKey(const Key('exam-plan')));
    await settle(tester);
    expect(find.textContaining('revision tasks over'), findsOneWidget);
    await tester.tap(find.byKey(const Key('exam-plan-confirm')));
    await _flush(tester);
    final added = planner.items.length;
    expect(added, greaterThan(5));
    expect(planner.items.map((i) => i.title), contains('Revise Hindi'));

    await tester.tap(find.byKey(const Key('exam-plan')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('exam-plan-confirm')));
    await _flush(tester);
    expect(planner.items.length, added, reason: 'no duplicates');
    expect(find.text('The plan is already in Planner.'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('exam-delete-e2')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('exam-delete-e2')));
    await settle(tester);
    expect(find.text('Hindi'), findsNothing);
  });

  testWidgets('Add an exam with the date picker', (tester) async {
    await pumpScreen(
      tester,
      const StudyScreen(),
      extra: [studyClockProvider.overrideWithValue(() => now)],
    );
    await settle(tester);
    expect(find.byKey(const Key('exam-empty')), findsOneWidget);
    await tester.tap(find.byKey(const Key('exam-add')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('exam-subject')), 'Geography');
    await tester.tap(find.byKey(const Key('exam-date')));
    await settle(tester);
    await tester.tap(find.text('30'));
    await tester.tap(find.text('OK'));
    await settle(tester);
    await tester.tap(find.byKey(const Key('exam-save')));
    await settle(tester);
    expect(find.text('Geography'), findsOneWidget);
    expect(find.textContaining('in 2 days'), findsOneWidget);
  });

  testWidgets('A new exam sets reminders; removing it removes them',
      (tester) async {
    final planner = InMemoryPlannerStore();
    await pumpScreen(
      tester,
      const StudyScreen(),
      planner: planner,
      extra: [
        studyClockProvider.overrideWithValue(() => now),
        plannerClockProvider.overrideWithValue(() => now),
      ],
    );
    await settle(tester);
    await scrollTo(tester, find.byKey(const Key('exam-add')));
    await tester.tap(find.byKey(const Key('exam-add')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('exam-subject')), 'Hindi');
    await tester.tap(find.byKey(const Key('exam-date')));
    await settle(tester);
    // Calendar opens on December 2026; go to January and pick the 10th.
    await tester.tap(find.byTooltip('Next month'));
    await settle(tester);
    await tester.tap(find.text('10'));
    await tester.tap(find.text('OK'));
    await settle(tester);
    expect(
      tester
          .widget<CheckboxListTile>(find.byKey(const Key('exam-remind')))
          .value,
      isTrue,
    );
    await tester.tap(find.byKey(const Key('exam-save')));
    await _flush(tester);
    expect(
      planner.items.map((i) => (i.title, i.due)),
      unorderedEquals([
        ('Hindi exam in a week', DateTime(2027, 1, 3, 20)),
        ('Hindi exam tomorrow', DateTime(2027, 1, 9, 20)),
      ]),
    );
    expect(planner.items.every((i) => i.kind == PlanKind.reminder), isTrue);
    expect(find.textContaining('week before and the evening before'),
        findsOneWidget);

    final c =
        ProviderScope.containerOf(tester.element(find.byType(StudyScreen)));
    final id = c.read(examsProvider).single.id;
    await tester.ensureVisible(find.byKey(Key('exam-delete-$id')));
    await settle(tester);
    await tester.tap(find.byKey(Key('exam-delete-$id')));
    await _flush(tester);
    expect(planner.items, isEmpty);
  });

  testWidgets('"next exam kab hai" answers from the saved dates',
      (tester) async {
    await pumpScreen(
      tester,
      const ChatScreen(),
      prefs: {...onboardedPrefs, 'exams.v1': _saved},
      extra: [
        clockProvider.overrideWithValue(() => now),
        aiGatewayProvider.overrideWithValue(FakeGateway()),
      ],
    );
    await tester.enterText(
        find.byKey(const Key('chat-input')), 'next exam kab hai?');
    await tester.pump();
    await tester.tap(find.byKey(const Key('chat-send')));
    await settle(tester);
    expect(find.textContaining('English', findRichText: true), findsWidgets);
    expect(find.textContaining('in 7 days', findRichText: true), findsWidgets);
  });

  testWidgets('"English exam on 4 January" adds it with reminders',
      (tester) async {
    final planner = InMemoryPlannerStore();
    await pumpScreen(
      tester,
      const ChatScreen(),
      planner: planner,
      extra: [
        clockProvider.overrideWithValue(() => now),
        studyClockProvider.overrideWithValue(() => now),
        plannerClockProvider.overrideWithValue(() => now),
        aiGatewayProvider.overrideWithValue(FakeGateway()),
      ],
    );
    Future<void> say(String text) async {
      await tester.enterText(find.byKey(const Key('chat-input')), text);
      await tester.pump();
      await tester.tap(find.byKey(const Key('chat-send')));
      await _flush(tester);
      await settle(tester);
    }

    await say('English exam on 4 January');
    final c =
        ProviderScope.containerOf(tester.element(find.byType(ChatScreen)));
    expect(c.read(examsProvider).single.day, DateTime(2027, 1, 4));
    expect(planner.items, hasLength(2));
    expect(find.textContaining('in 7 days', findRichText: true), findsWidgets);
    await say('English exam on 4 January');
    expect(c.read(examsProvider), hasLength(1));
    expect(find.textContaining('already in Study', findRichText: true),
        findsWidgets);
  });
}
