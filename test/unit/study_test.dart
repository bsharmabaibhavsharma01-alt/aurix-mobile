import 'dart:math';

import 'package:aurix/core/ai/ai_types.dart';
import 'package:aurix/core/planner/reminders.dart';
import 'package:aurix/core/settings/settings_controller.dart';
import 'package:aurix/core/study/ai_study.dart';
import 'package:aurix/core/study/flashcards.dart';
import 'package:aurix/core/study/focus_timer.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_ai.dart';
import '../support/fake_reminders.dart';

void main() {
  final now = DateTime(2026, 12, 11, 10);

  group('Flashcards', () {
    test('Leitner: knew moves up and later, forgot goes back to box 1', () {
      final card = Flashcard(
        id: 'c',
        deckId: 'd',
        front: 'Q',
        back: 'A',
        due: now,
        createdAt: now,
      );
      var c = reviewed(card, knew: true, now: now);
      expect(c.box, 2);
      expect(c.due, DateTime(2026, 12, 12));
      c = reviewed(c, knew: true, now: now);
      expect(c.box, 3);
      expect(c.due, DateTime(2026, 12, 14));
      c = reviewed(c.copyWith(box: 5), knew: true, now: now);
      expect(c.box, 5);
      expect(c.due, DateTime(2026, 12, 25));
      c = reviewed(c, knew: false, now: now);
      expect(c.box, 1);
      expect(isDue(c, now), isTrue);
    });

    test('Cards from notes in several styles', () {
      final cards = cardsFromNotes('''
- Photosynthesis - how plants make food
2. Osmosis: movement of water through a membrane
Q: Unit of force?
A: Newton
H2O = water
Just a sentence with no answer
''');
      expect(cards, [
        ('Photosynthesis', 'how plants make food'),
        ('Osmosis', 'movement of water through a membrane'),
        ('Unit of force?', 'Newton'),
        ('H2O', 'water'),
      ]);
    });

    test('Decks and cards: add, skip repeats, edit, review, delete', () async {
      SharedPreferences.setMockInitialValues({});
      final store = InMemoryFlashcardStore();
      final c = ProviderContainer(
        overrides: [
          flashcardStoreProvider.overrideWithValue(store),
          studyClockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(c.dispose);
      final ctrl = c.read(flashcardsProvider.notifier);
      await ctrl.ready();
      final deck = await ctrl.addDeck(' Physics ');
      expect(deck.name, 'Physics');
      expect(
        await ctrl.addCards(deck.id, [('Unit of force', 'Newton'), ('', 'x')]),
        1,
      );
      expect(await ctrl.addCards(deck.id, [('unit of force', 'N')]), 0);
      final id = c.read(flashcardsProvider).cards.single.id;
      await ctrl.editCard(id, 'SI unit of force', 'Newton (N)');
      await ctrl.review(id, knew: true);
      expect(store.cardList.single.box, 2);
      expect(store.cardList.single.front, 'SI unit of force');
      await ctrl.renameDeck(deck.id, 'Physics: Force');
      expect(c.read(flashcardsProvider).decks.single.name, 'Physics: Force');
      await ctrl.removeCard(id);
      expect(store.cardList, isEmpty);
      await ctrl.addCards(deck.id, [('a', 'b')]);
      await ctrl.removeDeck(deck.id);
      expect(store.deckList, isEmpty);
      expect(store.cardList, isEmpty);
    });
  });

  group('AI study help', () {
    test('Reads cards and quizzes from AI replies, fences and all', () {
      expect(
        parseCards('Here you go:\n```json\n[{"front":"Q1","back":"A1"},'
            '{"q":"Q2","a":"A2"},{"x":1}]\n```'),
        [('Q1', 'A1'), ('Q2', 'A2')],
      );
      final quiz = parseQuiz('[{"question":"2+2?","options":["3","4","5","6"],'
          '"answer":1,"why":"Basic sum"},{"question":"Bad","options":["a"],'
          '"answer":0},{"question":"Letter","options":["x","y"],"answer":"B"}]');
      expect(quiz, hasLength(2));
      expect(quiz.first.answer, 1);
      expect(quiz.first.why, 'Basic sum');
      expect(quiz.last.answer, 1);
      expect(parseQuiz('not json'), isEmpty);
    });

    test('Quiz and cards come from the AI gateway', () async {
      final quiz = await generateQuiz(
        ScriptedGateway(
          '[{"question":"Capital of India?","options":["Delhi","Pune",'
          '"Agra","Goa"],"answer":0,"why":"New Delhi"}]',
        ),
        topic: 'Geography',
      );
      expect(quiz.single.options.first, 'Delhi');
      final cards = await generateCards(
        ScriptedGateway('[{"front":"F","back":"B"}]'),
        topic: 'Anything',
      );
      expect(cards.single, ('F', 'B'));
    });

    test('Without Gemini or Groq the message says to add a key', () async {
      expect(
        () => generateQuiz(
          ScriptedGateway('I can only answer simple things offline.',
              engine: AiEngine.offline),
          topic: 'History',
        ),
        throwsA(
          isA<StudyAiException>()
              .having((e) => e.message, 'message', contains('free key')),
        ),
      );
    });

    test('Offline quiz from cards uses other answers as wrong options', () {
      final quiz = quizFromCards(
        [('A?', '1'), ('B?', '2'), ('C?', '3'), ('D?', '4'), ('E?', '5')],
        count: 3,
        random: Random(1),
      );
      expect(quiz, hasLength(3));
      for (final q in quiz) {
        expect(q.options, hasLength(4));
        expect(q.options.toSet(), hasLength(4));
        expect(
          q.options[q.answer],
          {'A?': '1', 'B?': '2', 'C?': '3', 'D?': '4', 'E?': '5'}[q.question],
        );
      }
      expect(quizFromCards([('A?', '1')]), isEmpty);
    });
  });

  group('Focus timer', () {
    test('Start, pause, resume, finish, count and rest', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      var clock = now;
      final rings = FakeReminderScheduler();
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          studyClockProvider.overrideWithValue(() => clock),
          reminderSchedulerProvider.overrideWithValue(rings),
        ],
      );
      addTearDown(c.dispose);
      final timer = c.read(focusTimerProvider.notifier);
      await timer.setLengths(focus: 15, rest: 10);
      expect(prefs.getInt('study.focusMinutes'), 15);
      await timer.start();
      expect(c.read(focusTimerProvider).phase, FocusPhase.focus);
      expect(
          rings.scheduled[focusNotifyId]!.at,
          now.add(
            const Duration(minutes: 15),
          ));

      clock = now.add(const Duration(minutes: 5));
      await timer.pause();
      expect(
          c.read(focusTimerProvider).left(clock), const Duration(minutes: 10));
      expect(rings.scheduled, isEmpty);
      clock = now.add(const Duration(minutes: 30));
      await timer.start();
      clock = clock.add(const Duration(minutes: 10));
      timer.tick();
      final s = c.read(focusTimerProvider);
      expect(s.phase, FocusPhase.rest);
      expect(s.sessionsToday, 1);
      expect(s.minutesToday, 15);
      expect(s.left(clock), const Duration(minutes: 10));

      await timer.skip();
      expect(c.read(focusTimerProvider).phase, FocusPhase.focus);
      expect(c.read(focusTimerProvider).sessionsToday, 1);
      await timer.reset();
      expect(c.read(focusTimerProvider).phase, FocusPhase.idle);
    });
  });
}
