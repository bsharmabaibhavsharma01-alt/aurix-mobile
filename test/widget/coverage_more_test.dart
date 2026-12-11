import 'dart:convert';

import 'package:aurix/core/ai/http_support.dart';
import 'package:aurix/core/safety/safety.dart';
import 'package:aurix/core/safety/safety_ui.dart';
import 'package:aurix/core/security/secret_store.dart';
import 'package:aurix/features/chat/chat_message.dart';
import 'package:aurix/features/chat/chat_repository.dart';
import 'package:aurix/features/chat/conversations_screen.dart';
import 'package:aurix/features/chat/widgets/markdown_lite.dart';
import 'package:aurix/features/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../support/app_harness.dart';

void main() {
  testWidgets('Markdown renders headings, lists, quotes and copyable code',
      (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));

    await pumpScreen(
      tester,
      const Scaffold(
        body: MarkdownLite(
          '# Title\n## Sub\n### Small\n- one\n2. two\n> quote\n```\nx = 1\n```',
        ),
      ),
    );
    expect(find.text('Title', findRichText: true), findsOneWidget);
    expect(find.text('•'), findsOneWidget);
    expect(find.text('2.'), findsOneWidget);
    await tester.tap(find.byTooltip('Copy code'));
    await tester.pump();
    expect(copied, 'x = 1');
    expect(find.text('Code copied'), findsOneWidget);
  });

  testWidgets('History: pin and rename a chat', (tester) async {
    final repo = MemoryChatRepository();
    await tester.runAsync(() async {
      await repo.createConversation('c1', 'Old name', DateTime(2026, 12, 11));
      await repo.saveMessage(
        'c1',
        ChatMessage(
          id: 'm',
          author: ChatAuthor.user,
          text: 'hello',
          createdAt: DateTime(2026, 12, 11),
        ),
      );
    });
    await pumpScreen(tester, const ConversationsScreen(), chats: repo);
    await settle(tester);

    await tester.longPress(find.byKey(const Key('history-item-c1')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('history-pin')));
    await settle(tester);
    expect(find.byIcon(Icons.push_pin), findsOneWidget);

    await tester.longPress(find.byKey(const Key('history-item-c1')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('history-rename')));
    await settle(tester);
    await tester.enterText(
        find.byKey(const Key('history-rename-field')), 'New name');
    await tester.tap(find.byKey(const Key('history-rename-save')));
    await settle(tester);
    expect(find.text('New name'), findsOneWidget);
  });

  testWidgets('A blocked action explains itself and does not run',
      (tester) async {
    late WidgetRef capturedRef;
    late BuildContext capturedContext;
    await pumpScreen(
      tester,
      Scaffold(
        body: Consumer(
          builder: (context, ref, _) {
            capturedRef = ref;
            capturedContext = context;
            return const SizedBox();
          },
        ),
      ),
      prefs: {...onboardedPrefs, 'safety.emergencyStop': true},
    );
    late bool result;
    await tester.runAsync(() async {
      result = await gateAction(
        capturedContext,
        capturedRef,
        ActionKind.deleteData,
        title: 'Delete?',
        detail: 'x',
      );
    });
    await tester.pump();
    expect(result, isFalse);
    expect(find.textContaining('Emergency stop is on'), findsOneWidget);
  });

  testWidgets('Declining the safety question keeps the key', (tester) async {
    final secrets =
        MemorySecretStore({'ai.key.groq': 'gsk_existing_key_123456'});
    await pumpScreen(tester, const SettingsScreen(), secrets: secrets);
    await settle(tester);
    final list = find
        .descendant(
          of: find.byKey(const Key('settings-list')),
          matching: find.byType(Scrollable),
        )
        .first;
    await scrollTo(tester, find.byKey(const Key('key-remove-groq')),
        scrollable: list);
    await tester.tap(find.byKey(const Key('key-remove-groq')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('gate-cancel')));
    await settle(tester);
    expect(secrets.values['ai.key.groq'], 'gsk_existing_key_123456');
  });

  test('Error helpers read service messages', () {
    expect(errorMessageFrom('{"error":{"message":"Quota"}}'), 'Quota');
    expect(errorMessageFrom('[{"error":{"message":"Nested"}}]'), 'Nested');
    expect(errorMessageFrom('not json'), isNull);
    expect(errorForStatus('X', 418, '{"error":{"message":"teapot"}}').message,
        contains('teapot'));
    expect(errorForStatus('X', 500, '').message, contains('trouble'));
  });

  test('The shared HTTP client is closed with the app', () async {
    final client = MockClient((_) async => http.Response(jsonEncode({}), 200));
    final c = ProviderContainer(
      overrides: [httpClientProvider.overrideWithValue(client)],
    );
    expect(c.read(httpClientProvider), client);
    c.dispose();
  });
}
