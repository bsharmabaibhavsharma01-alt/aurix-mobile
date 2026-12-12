import 'dart:convert';

import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/planner/planner.dart';
import 'package:aurix/core/study/flashcards.dart';
import 'package:aurix/core/study/homework.dart';
import 'package:aurix/core/study/timetable.dart';
import 'package:aurix/features/chat/chat_controller.dart';
import 'package:aurix/features/chat/chat_screen.dart';
import 'package:aurix/features/study/study_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/fake_ai.dart';

final now = DateTime(2026, 12, 14, 18);
final _table = jsonEncode([
  {'id': 't1', 'weekday': 3, 'start': 480, 'end': 520, 'subject': 'Maths'},
]);

Future<void> _flush(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  testWidgets('Add homework in Study, then tick it off', (tester) async {
    final planner = InMemoryPlannerStore();
    await pumpScreen(
      tester,
      const StudyScreen(),
      planner: planner,
      prefs: {...onboardedPrefs, TimetableController.key: _table},
      extra: [
        studyClockProvider.overrideWithValue(() => now),
        plannerClockProvider.overrideWithValue(() => now),
      ],
    );
    await settle(tester);
    expect(find.byKey(const Key('homework-empty')), findsOneWidget);
    await tester.tap(find.byKey(const Key('homework-add')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('homework-pick-Maths')));
    await tester.pump();
    expect(find.text('Your next Maths class'), findsOneWidget);
    await tester.enterText(
        find.byKey(const Key('homework-what')), 'Exercise 5.2');
    await tester.pump();
    await tester.tap(find.byKey(const Key('homework-save')));
    await _flush(tester);
    expect(planner.items.single.title, 'Maths homework: Exercise 5.2');
    expect(planner.items.single.due, DateTime(2026, 12, 16));
    expect(find.text('Maths homework: Exercise 5.2'), findsOneWidget);

    final id = planner.items.single.id;
    await tester.tap(find.byKey(Key('homework-done-$id')));
    await _flush(tester);
    expect(planner.items.single.done, isTrue);
    expect(find.byKey(const Key('homework-empty')), findsOneWidget);
  });

  testWidgets('Chat adds homework and lists what is pending', (tester) async {
    final planner = InMemoryPlannerStore();
    await pumpScreen(
      tester,
      const ChatScreen(),
      planner: planner,
      prefs: {...onboardedPrefs, TimetableController.key: _table},
      extra: [
        clockProvider.overrideWithValue(() => now),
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

    await say('maths homework ex 5.2');
    expect(planner.items.single.title, 'Maths homework: ex 5.2');
    expect(isHomework(planner.items.single), isTrue);
    expect(find.textContaining('next Maths class', findRichText: true),
        findsWidgets);

    await say('pending homework?');
    expect(find.textContaining('1 homework pending', findRichText: true),
        findsWidgets);
  });
}
