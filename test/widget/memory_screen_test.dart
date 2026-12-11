import 'package:aurix/core/memory/memory.dart';
import 'package:aurix/features/chat/chat_screen.dart';
import 'package:aurix/features/memory/memory_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';

List<MemoryItem> memoriesOf(WidgetTester tester, Type screen) =>
    ProviderScope.containerOf(tester.element(find.byType(screen)))
        .read(memoriesProvider);

void main() {
  testWidgets('Add, edit and forget memories', (tester) async {
    final store = InMemoryMemoryStore([
      MemoryItem(id: 'a', text: 'Likes tea', createdAt: DateTime(2026, 12)),
    ]);
    await pumpScreen(tester, const MemoryScreen(), memories: store);
    await settle(tester);
    expect(find.text('Likes tea'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('memory-add-field')),
      'exam on 4 January',
    );
    await tester.tap(find.byKey(const Key('memory-add')));
    await settle(tester);
    expect(find.text('Exam on 4 January'), findsOneWidget);
    expect(store.items.length, 2);

    await tester.tap(find.text('Likes tea'));
    await settle(tester);
    await tester.enterText(
      find.byKey(const Key('memory-edit-field')),
      'Likes masala chai',
    );
    await tester.tap(find.byKey(const Key('memory-edit-save')));
    await settle(tester);
    expect(find.text('Likes masala chai'), findsOneWidget);

    await tester.tap(find.byKey(const Key('memory-delete-a')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('gate-confirm')));
    await settle(tester);
    expect(find.text('Likes masala chai'), findsNothing);
    expect(store.items.single.text, 'Exam on 4 January');

    await tester.tap(find.byKey(const Key('memory-clear')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('gate-confirm')));
    await settle(tester);
    expect(find.byKey(const Key('memory-empty')), findsOneWidget);
    expect(store.items, isEmpty);
  });

  testWidgets('Memory can be turned off', (tester) async {
    await pumpScreen(tester, const MemoryScreen());
    await tester.tap(find.byKey(const Key('memory-enabled')));
    await settle(tester);
    final c = ProviderScope.containerOf(
      tester.element(find.byType(MemoryScreen)),
    );
    expect(c.read(memoryEnabledProvider), isFalse);
    expect(find.textContaining('Off: AURIX'), findsOneWidget);
  });

  testWidgets('Chat offers to remember a fact, and saves on tap',
      (tester) async {
    await pumpScreen(tester, const ChatScreen());
    await tester.enterText(
      find.byKey(const Key('chat-input')),
      'My birthday is on 5 May',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('chat-send')));
    await settle(tester);
    expect(find.byKey(const Key('memory-offer')), findsOneWidget);
    expect(find.text('My birthday is on 5 May'), findsWidgets);
    await tester.tap(find.byKey(const Key('memory-offer-yes')));
    await settle(tester);
    expect(find.byKey(const Key('memory-offer')), findsNothing);
    final saved = memoriesOf(tester, ChatScreen).single;
    expect(saved.text, 'My birthday is on 5 May');
    expect(saved.source, MemorySource.suggested);
  });

  testWidgets('Chat "forget" removes a memory after a tap; "No" keeps it',
      (tester) async {
    final store = InMemoryMemoryStore([
      MemoryItem(id: 'a', text: 'Likes cricket', createdAt: DateTime(2026)),
    ]);
    await pumpScreen(tester, const ChatScreen(), memories: store);
    await settle(tester);
    Future<void> say(String text) async {
      await tester.enterText(find.byKey(const Key('chat-input')), text);
      await tester.pump();
      await tester.tap(find.byKey(const Key('chat-send')));
      await settle(tester);
    }

    await say('forget cricket');
    await tester.tap(find.byKey(const Key('memory-offer-no')));
    await settle(tester);
    expect(store.items, hasLength(1));

    await say('cricket wali baat bhool jao');
    expect(find.text('Forget this?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('memory-offer-yes')));
    await settle(tester);
    expect(store.items, isEmpty);
  });

  testWidgets('Settings and More open the Memory screen', (tester) async {
    await pumpAurixApp(tester);
    await tester.tap(find.byKey(const Key('tab-more')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('more-memory')));
    await settle(tester);
    expect(find.byType(MemoryScreen), findsOneWidget);
  });
}
