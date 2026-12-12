import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/study/flashcards.dart';
import 'package:aurix/core/study/marks.dart';
import 'package:aurix/features/chat/chat_controller.dart';
import 'package:aurix/features/chat/chat_screen.dart';
import 'package:aurix/features/study/study_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/fake_ai.dart';

final now = DateTime(2026, 12, 14, 18);

Future<void> _scrollTo(WidgetTester tester, Key key) async {
  await tester.scrollUntilVisible(find.byKey(key), 200,
      scrollable: find.byType(Scrollable).first);
  await tester.pump();
}

void main() {
  testWidgets('Add marks in Study, see averages and change the target',
      (tester) async {
    await pumpScreen(
      tester,
      const StudyScreen(),
      prefs: {
        ...onboardedPrefs,
        'exams.v1':
            '[{"id":"e1","subject":"English","date":"2027-01-04T00:00:00.000"}]',
      },
      extra: [studyClockProvider.overrideWithValue(() => now)],
    );
    await settle(tester);
    await _scrollTo(tester, const Key('marks-add'));
    expect(find.byKey(const Key('marks-empty')), findsOneWidget);

    await tester.tap(find.byKey(const Key('marks-add')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('marks-pick-English')));
    await tester.enterText(find.byKey(const Key('marks-got')), '120');
    await tester.pump();
    expect(find.byKey(const Key('marks-problem')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('marks-got')), '85');
    await tester.enterText(find.byKey(const Key('marks-name')), 'Unit test 1');
    await tester.pump();
    await tester.tap(find.byKey(const Key('marks-save')));
    await settle(tester);
    expect(find.text('Overall 85.0% · 5.0% to go'), findsOneWidget);
    expect(find.text('English · Unit test 1'), findsOneWidget);

    await tester.tap(find.byKey(const Key('marks-target')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('marks-target-field')), '80');
    await tester.tap(find.byKey(const Key('marks-target-save')));
    await settle(tester);
    expect(find.text('Overall 85.0% · on target'), findsOneWidget);
  });

  testWidgets('Chat saves a result and gives the averages', (tester) async {
    await pumpScreen(
      tester,
      const ChatScreen(),
      extra: [
        clockProvider.overrideWithValue(() => now),
        studyClockProvider.overrideWithValue(() => now),
        aiGatewayProvider.overrideWithValue(FakeGateway()),
      ],
    );
    Future<void> say(String text) async {
      await tester.enterText(find.byKey(const Key('chat-input')), text);
      await tester.pump();
      await tester.tap(find.byKey(const Key('chat-send')));
      await settle(tester);
    }

    await say('maths mein 42/50 aaye');
    final c =
        ProviderScope.containerOf(tester.element(find.byType(ChatScreen)));
    expect(c.read(marksProvider).single.got, 42);
    expect(find.textContaining('84.0%', findRichText: true), findsWidgets);
    await say('got 45 out of 50 in maths');
    expect(find.textContaining('average is now 87.0%', findRichText: true),
        findsWidgets);
    await say('mera average kya hai');
    expect(find.textContaining('3.0% to go', findRichText: true),
        findsWidgets);
  });
}
