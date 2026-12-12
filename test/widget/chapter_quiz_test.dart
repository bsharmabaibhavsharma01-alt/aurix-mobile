import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/ai/ai_types.dart';
import 'package:aurix/core/study/flashcards.dart';
import 'package:aurix/core/study/syllabus.dart';
import 'package:aurix/features/study/chapter_quiz.dart';
import 'package:aurix/features/study/study_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/fake_ai.dart';

final now = DateTime(2026, 12, 28, 9);
final _prefs = {
  ...onboardedPrefs,
  'exams.v1':
      '[{"id":"g","subject":"Geography","date":"2026-12-31T00:00:00.000"}]',
  SyllabusController.key:
      '[{"id":"a","subject":"Geography","name":"Climate","state":"todo"}]',
};

Future<void> _flush(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  test('The quiz topic names the board, subject and chapter', () {
    expect(
      chapterQuizTopic(
          const Chapter(id: 'a', subject: 'Geography', name: 'Climate')),
      'ICSE Class 10 Geography: Climate',
    );
  });

  testWidgets('Quiz me on a planned chapter opens an AI quiz',
      (tester) async {
    await pumpScreen(
      tester,
      const StudyScreen(),
      prefs: _prefs,
      extra: [
        studyClockProvider.overrideWithValue(() => now),
        aiGatewayProvider.overrideWithValue(ScriptedGateway(
          '[{"question":"Monsoon winds blow from?","options":["Sea",'
          '"Desert","Hills","Ice"],"answer":0,"why":"Moist sea winds"}]',
        )),
      ],
    );
    await settle(tester);
    await scrollTo(tester, find.byKey(const Key('plan-quiz-a')));
    await tester.tap(find.byKey(const Key('plan-quiz-a')));
    await _flush(tester);
    await settle(tester);
    expect(find.text('Monsoon winds blow from?'), findsOneWidget);
  });

  testWidgets('Without an AI key the quiz says how to get one',
      (tester) async {
    await pumpScreen(
      tester,
      const StudyScreen(),
      prefs: _prefs,
      extra: [
        studyClockProvider.overrideWithValue(() => now),
        aiGatewayProvider.overrideWithValue(
            ScriptedGateway('Offline', engine: AiEngine.offline)),
      ],
    );
    await settle(tester);
    await scrollTo(tester, find.byKey(const Key('plan-quiz-a')));
    await tester.tap(find.byKey(const Key('plan-quiz-a')));
    await _flush(tester);
    expect(find.textContaining('free key'), findsOneWidget);
  });
}
