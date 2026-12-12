import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/features/chat/chat_screen.dart';
import 'package:aurix/features/review/review_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/fake_ai.dart';

Future<void> _flush(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  testWidgets('Review shows the numbers and AI tips', (tester) async {
    await pumpScreen(
      tester,
      const ReviewScreen(),
      extra: [
        aiGatewayProvider.overrideWithValue(
          ScriptedGateway('1. Start with maths.\n2. Sleep early.\n3. Revise.'),
        ),
      ],
    );
    await settle(tester);
    expect(find.text('0'), findsWidgets);
    expect(find.textContaining('No tasks ticked off'), findsOneWidget);
    await tester.tap(find.byKey(const Key('review-ask')));
    await _flush(tester);
    expect(find.textContaining('Start with maths'), findsOneWidget);
  });

  testWidgets('Without an AI key the tips say how to get one', (tester) async {
    await pumpScreen(tester, const ReviewScreen());
    await settle(tester);
    await tester.tap(find.byKey(const Key('review-ask')));
    await _flush(tester);
    expect(find.byKey(const Key('review-error')), findsOneWidget);
  });

  testWidgets('"how was my week" in Chat gives the summary', (tester) async {
    await pumpScreen(
      tester,
      const ChatScreen(),
      extra: [aiGatewayProvider.overrideWithValue(FakeGateway())],
    );
    await tester.enterText(
        find.byKey(const Key('chat-input')), 'how was my week?');
    await tester.pump();
    await tester.tap(find.byKey(const Key('chat-send')));
    await settle(tester);
    expect(find.textContaining('Your last 7 days', findRichText: true),
        findsOneWidget);
  });

  testWidgets('Share study report sends the plain report', (tester) async {
    final sharer = RecordingSharer();
    await pumpScreen(
      tester,
      const ReviewScreen(),
      sharer: sharer,
      prefs: {
        ...onboardedPrefs,
        'marks.v1': '[{"id":"m","subject":"Maths","got":42,"outOf":50,'
            '"date":"2026-12-10T00:00:00.000"}]',
      },
    );
    await settle(tester);
    await tester.scrollUntilVisible(
        find.byKey(const Key('review-share')), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(const Key('review-share')));
    await _flush(tester);
    if (find.byKey(const Key('gate-confirm')).evaluate().isNotEmpty) {
      await tester.tap(find.byKey(const Key('gate-confirm')));
      await _flush(tester);
    }
    expect(sharer.shared, hasLength(1));
    expect(sharer.shared.single, startsWith('AURIX study report'));
    expect(sharer.shared.single, contains('Maths: 84.0%'));
  });
}
