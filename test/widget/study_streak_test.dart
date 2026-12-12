import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/study/flashcards.dart';
import 'package:aurix/core/study/study_streak.dart';
import 'package:aurix/features/chat/chat_controller.dart';
import 'package:aurix/features/chat/chat_screen.dart';
import 'package:aurix/features/study/focus_screen.dart';
import 'package:aurix/features/study/study_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/fake_ai.dart';

final now = DateTime(2026, 12, 14, 18);
final _studied = {
  ...onboardedPrefs,
  'study.minutes.2026-12-14': 45,
  'study.minutes.2026-12-13': 30,
  'study.minutes.2026-12-12': 60,
};

void main() {
  testWidgets('Study shows today against the goal and the streak',
      (tester) async {
    await pumpScreen(
      tester,
      const StudyScreen(),
      prefs: _studied,
      extra: [studyClockProvider.overrideWithValue(() => now)],
    );
    await settle(tester);
    expect(find.text('45 of 60 min today · 🔥 3-day streak'), findsOneWidget);
  });

  testWidgets('The daily goal can be changed in the focus timer',
      (tester) async {
    await pumpScreen(
      tester,
      const FocusScreen(),
      prefs: _studied,
      extra: [studyClockProvider.overrideWithValue(() => now)],
    );
    await tester.pump();
    await tester.scrollUntilVisible(
        find.byKey(const Key('focus-goal-90')), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(const Key('focus-goal-90')));
    await tester.pump();
    final c =
        ProviderScope.containerOf(tester.element(find.byType(FocusScreen)));
    expect(c.read(dailyStudyGoalProvider), 90);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('"mera study streak" answers in Chat', (tester) async {
    await pumpScreen(
      tester,
      const ChatScreen(),
      prefs: _studied,
      extra: [
        clockProvider.overrideWithValue(() => now),
        aiGatewayProvider.overrideWithValue(FakeGateway()),
      ],
    );
    await tester.enterText(
        find.byKey(const Key('chat-input')), 'mera study streak kitna hai');
    await tester.pump();
    await tester.tap(find.byKey(const Key('chat-send')));
    await settle(tester);
    expect(find.textContaining('3-day', findRichText: true), findsWidgets);
    expect(find.textContaining('45 of 60', findRichText: true), findsWidgets);
  });
}
