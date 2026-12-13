import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/features/chat/chat_controller.dart';
import 'package:aurix/features/chat/chat_screen.dart';
import 'package:aurix/features/whats_new/whats_new_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/fake_ai.dart';

void main() {
  test('Every V2 item says what it does and where it is', () {
    expect(whatsNewV2.length, greaterThanOrEqualTo(18));
    for (final i in whatsNewV2) {
      expect(i.title, isNotEmpty);
      expect(i.text, isNotEmpty);
      expect(i.where, isNotEmpty);
    }
    expect({for (final i in whatsNewV2) i.title}.length, whatsNewV2.length,
        reason: 'no repeats');
  });

  testWidgets('More opens What\'s new', (tester) async {
    await pumpAurixApp(tester);
    await tester.tap(find.byKey(const Key('tab-more')));
    await settle(tester);
    await scrollTo(tester, find.byKey(const Key('more-whats-new')));
    await tester.tap(find.byKey(const Key('more-whats-new')));
    await settle(tester);
    expect(find.byType(WhatsNewScreen), findsOneWidget);
    expect(find.text('Add exams by chat'), findsOneWidget);
  });

  testWidgets('"what\'s new?" in Chat lists the newest features',
      (tester) async {
    await pumpScreen(
      tester,
      const ChatScreen(),
      extra: [aiGatewayProvider.overrideWithValue(FakeGateway())],
    );
    await tester.enterText(find.byKey(const Key('chat-input')), "what's new?");
    await tester.pump();
    await tester.tap(find.byKey(const Key('chat-send')));
    await settle(tester);
    expect(find.textContaining('Add exams by chat', findRichText: true),
        findsWidgets);
    expect(find.textContaining("More → What's new", findRichText: true),
        findsWidgets);
  });

  testWidgets('"study status" gives the day in four lines', (tester) async {
    await pumpScreen(
      tester,
      const ChatScreen(),
      prefs: {
        ...onboardedPrefs,
        'study.minutes.2026-12-14': 30,
        'exams.v1':
            '[{"id":"e","subject":"English","date":"2026-12-20T00:00:00.000"}]',
      },
      extra: [
        clockProvider.overrideWithValue(() => DateTime(2026, 12, 14, 18)),
        aiGatewayProvider.overrideWithValue(FakeGateway()),
      ],
    );
    await tester.enterText(find.byKey(const Key('chat-input')), 'study status');
    await tester.pump();
    await tester.tap(find.byKey(const Key('chat-send')));
    await settle(tester);
    expect(find.textContaining('30/60 min', findRichText: true), findsWidgets);
    expect(find.textContaining('English in 6 days', findRichText: true),
        findsWidgets);
  });
}
