import 'package:aurix/features/chat/chat_message.dart';
import 'package:aurix/features/chat/chat_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';

void main() {
  testWidgets('Home offers to continue the latest chat', (tester) async {
    final repo = MemoryChatRepository();
    await tester.runAsync(() async {
      final now = DateTime.now();
      final t = DateTime(now.year, now.month, now.day, 0, 1);
      await repo.createConversation('c1', 'Preboard plan', t);
      await repo.saveMessage(
        'c1',
        ChatMessage(
            id: 'm1',
            author: ChatAuthor.user,
            text: 'Plan please',
            createdAt: t),
      );
    });
    await pumpAurixApp(tester, chats: repo);
    await scrollTo(tester, find.byKey(const Key('home-recent-chat')));
    expect(find.text('Preboard plan'), findsOneWidget);
    await tester.tap(find.byKey(const Key('home-recent-chat')));
    await settle(tester);
    final chat = find.byKey(const Key('screen-chat'));
    expect(find.descendant(of: chat, matching: find.text('Plan please')),
        findsOneWidget);
    expect(find.descendant(of: chat, matching: find.text('Today')),
        findsOneWidget);
  });

  testWidgets('Very large phone text is capped at 1.4x', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpAurixApp(tester);
    final context = tester.element(find.byKey(const Key('home-screen')));
    expect(MediaQuery.textScalerOf(context).scale(10), closeTo(14, 0.01));
    expect(tester.takeException(), isNull);
  });
}
