import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/ai/ai_types.dart';
import 'package:aurix/core/study/flashcards.dart';
import 'package:aurix/features/study/focus_screen.dart';
import 'package:aurix/features/study/study_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/fake_ai.dart';

final now = DateTime(2026, 12, 11, 10);

void main() {
  testWidgets('Make a deck, add a card and notes, review, quiz',
      (tester) async {
    final store = InMemoryFlashcardStore();
    await pumpScreen(
      tester,
      const StudyScreen(),
      flashcards: store,
      extra: [studyClockProvider.overrideWithValue(() => now)],
    );
    await settle(tester);
    await scrollTo(tester, find.byKey(const Key('study-no-decks')));
    expect(find.byKey(const Key('study-no-decks')), findsOneWidget);

    await tester.tap(find.byKey(const Key('study-new-deck')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('deck-name')), 'Physics');
    await tester.tap(find.byKey(const Key('deck-name-save')));
    await settle(tester);
    expect(find.byKey(const Key('screen-deck')), findsOneWidget);
    expect(find.byKey(const Key('deck-empty')), findsOneWidget);

    await tester.tap(find.byKey(const Key('deck-add-card')));
    await settle(tester);
    await tester.enterText(
        find.byKey(const Key('card-front')), 'Unit of force');
    await tester.enterText(find.byKey(const Key('card-back')), 'Newton');
    await tester.tap(find.byKey(const Key('card-save')));
    await settle(tester);

    await tester.tap(find.byKey(const Key('deck-from-notes')));
    await settle(tester);
    await tester.enterText(
      find.byKey(const Key('notes-field')),
      'Unit of work - Joule\nUnit of power - Watt',
    );
    await tester.tap(find.byKey(const Key('notes-save')));
    await settle(tester);
    expect(store.cardList, hasLength(3));
    expect(find.text('3 cards · 3 to review now'), findsOneWidget);
    // Let the "Added 2 cards" message go away.
    await tester.pump(const Duration(seconds: 6));
    await settle(tester);

    await tester.tap(find.byKey(const Key('deck-review')));
    await settle(tester);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const Key('review-card')));
      await settle(tester);
      await tester
          .tap(find.byKey(Key(i == 0 ? 'review-again' : 'review-knew')));
      await settle(tester);
    }
    expect(find.text('You knew 2 of 3.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('review-done')));
    await settle(tester);
    expect(find.text('3 cards · 1 to review now'), findsOneWidget);

    await tester.tap(find.byKey(const Key('deck-quiz')));
    await settle(tester);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const Key('quiz-option-0')));
      await settle(tester);
      await tester.tap(find.byKey(const Key('quiz-next')));
      await settle(tester);
    }
    expect(find.byKey(const Key('quiz-score')), findsOneWidget);
    await tester.tap(find.byKey(const Key('quiz-done')));
    await settle(tester);

    await tester.tap(find.byKey(const Key('deck-delete')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('gate-confirm')));
    await settle(tester);
    expect(store.deckList, isEmpty);
    await scrollTo(tester, find.byKey(const Key('study-no-decks')));
    expect(find.byKey(const Key('study-no-decks')), findsOneWidget);
  });

  testWidgets('AI quiz from a topic, and a clear message offline',
      (tester) async {
    await pumpScreen(
      tester,
      const StudyScreen(),
      extra: [
        aiGatewayProvider.overrideWithValue(
          ScriptedGateway(
            '[{"question":"Refraction is?","options":["Bending of light",'
            '"Echo","Heat","Magnet"],"answer":0,"why":"Light bends"}]',
          ),
        ),
      ],
    );
    await settle(tester);
    await scrollTo(tester, find.byKey(const Key('quiz-start')));
    await tester.tap(find.byKey(const Key('quiz-start')));
    await settle(tester);
    expect(find.textContaining('Write a topic'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('quiz-topic')), 'Refraction');
    await scrollTo(tester, find.byKey(const Key('quiz-start')));
    await tester.tap(find.byKey(const Key('quiz-start')));
    await settle(tester);
    expect(find.text('Refraction is?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('quiz-option-1')));
    await settle(tester);
    expect(find.text('Light bends'), findsOneWidget);
    await tester.tap(find.byKey(const Key('quiz-next')));
    await settle(tester);
    expect(find.text('Score: 0 / 1'), findsOneWidget);
  });

  testWidgets('AI quiz without a key explains what to do', (tester) async {
    await pumpScreen(
      tester,
      const StudyScreen(),
      extra: [
        aiGatewayProvider.overrideWithValue(
          ScriptedGateway('Offline', engine: AiEngine.offline),
        ),
      ],
    );
    await settle(tester);
    await scrollTo(tester, find.byKey(const Key('quiz-start')));
    await tester.enterText(find.byKey(const Key('quiz-topic')), 'History');
    await scrollTo(tester, find.byKey(const Key('quiz-start')));
    await tester.tap(find.byKey(const Key('quiz-start')));
    await settle(tester);
    expect(find.textContaining('free key'), findsOneWidget);
  });

  testWidgets('Focus timer starts, pauses and changes length', (tester) async {
    await pumpScreen(tester, const StudyScreen());
    await settle(tester);
    await tester.tap(find.byKey(const Key('study-focus')));
    await settle(tester);
    expect(find.byType(FocusScreen), findsOneWidget);
    await tester.tap(find.byKey(const Key('focus-len-45')));
    await tester.pump();
    expect(find.text('45:00'), findsOneWidget);
    await tester.tap(find.byKey(const Key('focus-start')));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Focus'), findsOneWidget);
    await tester.tap(find.byKey(const Key('focus-start')));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Paused'), findsOneWidget);
    await tester.tap(find.byKey(const Key('focus-reset')));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Ready to focus'), findsOneWidget);
    await tester.pageBack();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  });
}
