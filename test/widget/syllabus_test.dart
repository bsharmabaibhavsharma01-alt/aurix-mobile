import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/study/flashcards.dart';
import 'package:aurix/core/study/syllabus.dart';
import 'package:aurix/features/chat/chat_controller.dart';
import 'package:aurix/features/chat/chat_screen.dart';
import 'package:aurix/features/study/study_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/fake_ai.dart';

final now = DateTime(2026, 12, 14, 18);
const _saved = '['
    '{"id":"a","subject":"Geography","name":"Climate","state":"done"},'
    '{"id":"b","subject":"Geography","name":"Soil Resources","state":"todo"},'
    '{"id":"c","subject":"Geography","name":"Minerals","state":"todo"}]';

void main() {
  testWidgets('Paste chapters, tick them, and see it on the exam',
      (tester) async {
    await pumpScreen(
      tester,
      const StudyScreen(),
      prefs: {
        ...onboardedPrefs,
        'exams.v1':
            '[{"id":"e1","subject":"Geography","date":"2027-01-09T00:00:00.000"}]',
      },
      extra: [studyClockProvider.overrideWithValue(() => now)],
    );
    await settle(tester);
    await scrollTo(tester, find.byKey(const Key('syllabus-add')));
    await tester.tap(find.byKey(const Key('syllabus-add')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('syllabus-pick-Geography')));
    await tester.enterText(find.byKey(const Key('syllabus-list')),
        '1. Climate\n2. Soil Resources\n3. Natural Vegetation\n4. Minerals');
    await tester.pump();
    expect(find.text('4 chapters'), findsOneWidget);
    await tester.tap(find.byKey(const Key('syllabus-save')));
    await settle(tester);
    expect(find.text('0 of 4 studied · 0 revised (0%)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('syllabus-open-Geography')));
    await settle(tester);
    final c =
        ProviderScope.containerOf(tester.element(find.byType(StudyScreen)));
    final climate = c.read(syllabusProvider).first;
    await tester.tap(find.byKey(Key('chapter-${climate.id}')));
    await settle(tester);
    expect(find.text('1 of 4 studied · 0 revised (25%)'), findsOneWidget);
    await tester.tap(find.byKey(Key('chapter-${climate.id}')));
    await settle(tester);
    expect(find.text('1 of 4 studied · 1 revised (25%)'), findsOneWidget);

    await tester.scrollUntilVisible(find.byKey(const Key('exam-e1')), -200,
        scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('syllabus 25%'), findsOneWidget);
  });

  testWidgets('Chat marks a chapter and says what is left', (tester) async {
    await pumpScreen(
      tester,
      const ChatScreen(),
      prefs: {...onboardedPrefs, SyllabusController.key: _saved},
      extra: [
        clockProvider.overrideWithValue(() => now),
        aiGatewayProvider.overrideWithValue(FakeGateway()),
      ],
    );
    Future<void> say(String text) async {
      await tester.enterText(find.byKey(const Key('chat-input')), text);
      await tester.pump();
      await tester.tap(find.byKey(const Key('chat-send')));
      await settle(tester);
    }

    await say('Soil Resources chapter ho gaya');
    expect(find.textContaining('2 of 3 chapters studied', findRichText: true),
        findsWidgets);
    await say('geography syllabus kitna hua?');
    expect(find.textContaining('2/3 studied (67%)', findRichText: true),
        findsWidgets);
    expect(find.textContaining('Not started: Minerals', findRichText: true),
        findsWidgets);
  });
}
