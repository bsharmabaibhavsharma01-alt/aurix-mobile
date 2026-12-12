import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/planner/planner.dart';
import 'package:aurix/core/study/flashcards.dart';
import 'package:aurix/core/study/syllabus.dart';
import 'package:aurix/features/chat/chat_controller.dart';
import 'package:aurix/features/chat/chat_screen.dart';
import 'package:aurix/features/home/home_screen.dart';
import 'package:aurix/features/study/study_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/fake_ai.dart';

final now = DateTime(2026, 12, 28, 9);
final _prefs = {
  ...onboardedPrefs,
  'exams.v1':
      '[{"id":"g","subject":"Geography","date":"2026-12-31T00:00:00.000"}]',
  SyllabusController.key: '['
      '{"id":"a","subject":"Geography","name":"Climate","state":"todo"},'
      '{"id":"b","subject":"Geography","name":"Soil Resources","state":"todo"},'
      '{"id":"c","subject":"Geography","name":"Minerals","state":"todo"}]',
};

void main() {
  testWidgets('Study shows today\'s chapters; ticking one moves on',
      (tester) async {
    await pumpScreen(
      tester,
      const StudyScreen(),
      prefs: _prefs,
      extra: [studyClockProvider.overrideWithValue(() => now)],
    );
    await settle(tester);
    await scrollTo(tester, find.byKey(const Key('study-today-plan')));
    expect(find.text('Study Climate'), findsOneWidget);
    expect(find.text('Geography exam in 3 days'), findsOneWidget);
    await tester.tap(find.byKey(const Key('plan-done-a')));
    await settle(tester);
    final c =
        ProviderScope.containerOf(tester.element(find.byType(StudyScreen)));
    expect(c.read(syllabusProvider).first.state, ChapterState.done);
    expect(find.text('Study Climate'), findsNothing);
    expect(find.text('Study Soil Resources'), findsOneWidget);
  });

  testWidgets('Home shows the first chapter to study', (tester) async {
    await pumpScreen(
      tester,
      const HomeScreen(),
      prefs: _prefs,
      extra: [
        plannerClockProvider.overrideWithValue(() => now),
        studyClockProvider.overrideWithValue(() => now),
      ],
    );
    await settle(tester);
    expect(find.text('🎯 Study today: Climate'), findsOneWidget);
  });

  testWidgets('"aaj kya padhu?" lists today\'s chapters', (tester) async {
    await pumpScreen(
      tester,
      const ChatScreen(),
      prefs: _prefs,
      extra: [
        clockProvider.overrideWithValue(() => now),
        aiGatewayProvider.overrideWithValue(FakeGateway()),
      ],
    );
    await tester.enterText(find.byKey(const Key('chat-input')), 'aaj kya padhu?');
    await tester.pump();
    await tester.tap(find.byKey(const Key('chat-send')));
    await settle(tester);
    expect(find.textContaining('Climate', findRichText: true), findsWidgets);
    expect(find.textContaining('in 3 days', findRichText: true), findsWidgets);
  });
}
