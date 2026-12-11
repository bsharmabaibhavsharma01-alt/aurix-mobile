import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/ai/ai_types.dart';
import 'package:aurix/features/chat/chat_message.dart';
import 'package:aurix/features/chat/chat_repository.dart';
import 'package:aurix/features/chat/conversations_screen.dart';
import 'package:aurix/features/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/fake_ai.dart';

Future<MemoryChatRepository> _seeded() async {
  final repo = MemoryChatRepository();
  final t = DateTime(2026, 12, 11, 9);
  await repo.createConversation('c1', 'Study plan', t);
  await repo.saveMessage(
    'c1',
    ChatMessage(
        id: 'u1', author: ChatAuthor.user, text: 'Plan my study', createdAt: t),
  );
  await repo.saveMessage(
    'c1',
    ChatMessage(
      id: 'a1',
      author: ChatAuthor.aurix,
      text: 'Start with Geography at 5 PM.',
      createdAt: t,
      engine: AiEngine.gemini,
    ),
  );
  await repo.createConversation(
      'c2', 'GST question', t.add(const Duration(hours: 1)));
  await repo.saveMessage(
    'c2',
    ChatMessage(
      id: 'u2',
      author: ChatAuthor.user,
      text: 'What is GST',
      createdAt: t.add(const Duration(hours: 1)),
    ),
  );
  return repo;
}

void main() {
  testWidgets('History lists chats and opens one in the Chat tab',
      (tester) async {
    final repo = (await tester.runAsync(_seeded))!;
    await pumpAurixApp(
      tester,
      chats: repo,
    );
    await tester.tap(find.byKey(const Key('tab-chat')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('chat-history')));
    await settle(tester);

    expect(find.byType(ConversationsScreen), findsOneWidget);
    expect(find.text('Study plan'), findsOneWidget);
    expect(find.text('GST question'), findsOneWidget);

    await tester.tap(find.byKey(const Key('history-item-c1')));
    await settle(tester);
    expect(find.byType(ConversationsScreen), findsNothing);
    expect(find.text('Plan my study'), findsOneWidget);
    expect(
      find.textContaining('Geography at 5 PM', findRichText: true),
      findsOneWidget,
    );
  });

  testWidgets('Search filters the history', (tester) async {
    final repo = (await tester.runAsync(_seeded))!;
    await pumpScreen(
      tester,
      const ConversationsScreen(),
      chats: repo,
    );
    await settle(tester);
    await tester.enterText(
        find.byKey(const Key('history-search')), 'geography');
    await settle(tester);
    expect(find.text('Study plan'), findsOneWidget);
    expect(find.text('GST question'), findsNothing);

    await tester.enterText(find.byKey(const Key('history-search')), 'zzz');
    await settle(tester);
    expect(find.byKey(const Key('history-empty')), findsOneWidget);
  });

  testWidgets('Long press deletes a chat', (tester) async {
    final repo = (await tester.runAsync(_seeded))!;
    await pumpScreen(
      tester,
      const ConversationsScreen(),
      chats: repo,
    );
    await settle(tester);
    await tester.longPress(find.byKey(const Key('history-item-c2')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('history-delete')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('gate-confirm')));
    await settle(tester);
    expect(find.text('GST question'), findsNothing);
    expect(find.text('Study plan'), findsOneWidget);
  });

  testWidgets('Chats from the Chat tab appear in History', (tester) async {
    await pumpAurixApp(
      tester,
      extra: [aiGatewayProvider.overrideWithValue(ScriptedGateway('Sure!'))],
    );
    await tester.tap(find.byKey(const Key('tab-chat')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('suggestion-1')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('chat-history')));
    await settle(tester);
    expect(find.text('Explain GST in simple words'), findsOneWidget);
  });

  testWidgets('Settings counts saved chats and deletes them all',
      (tester) async {
    final repo = (await tester.runAsync(_seeded))!;
    await pumpScreen(
      tester,
      const SettingsScreen(),
      chats: repo,
    );
    await settle(tester);
    final list = find
        .descendant(
          of: find.byKey(const Key('settings-list')),
          matching: find.byType(Scrollable),
        )
        .first;
    await scrollTo(tester, find.byKey(const Key('settings-delete-chats')),
        scrollable: list);
    expect(find.text('2 saved chats'), findsOneWidget);
    await tester.tap(find.byKey(const Key('settings-delete-chats')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('gate-confirm')));
    await settle(tester);
    expect(find.text('0 saved chats'), findsOneWidget);
  });
}
