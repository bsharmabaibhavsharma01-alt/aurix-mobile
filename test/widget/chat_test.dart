import 'dart:convert';

import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/ai/ai_types.dart';
import 'package:aurix/features/chat/chat_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aurix/core/ai/http_support.dart';
import 'package:aurix/core/security/secret_store.dart';
import 'package:aurix/features/settings/settings_screen.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../support/app_harness.dart';
import '../support/fake_ai.dart';

Future<FakeGateway> _openChat(
  WidgetTester tester, {
  Map<String, Object> prefs = const {
    ...onboardedPrefs,
    'settings.name': 'Baibhav Sharma',
  },
}) async {
  final gateway = FakeGateway();
  await pumpScreen(
    tester,
    const ChatScreen(),
    prefs: prefs,
    extra: [aiGatewayProvider.overrideWithValue(gateway)],
  );
  await tester.pump();
  return gateway;
}

void main() {
  testWidgets('Empty chat greets by name and offers suggestions',
      (tester) async {
    await _openChat(tester);
    expect(find.text('How can I help, Baibhav?'), findsOneWidget);
    expect(find.byKey(const Key('suggestion-0')), findsOneWidget);
    expect(find.byKey(const Key('chat-add-key')), findsOneWidget);
  });

  testWidgets('Hinglish users get Hinglish suggestions', (tester) async {
    await _openChat(
      tester,
      prefs: const {...onboardedPrefs, 'settings.language': 'hinglish'},
    );
    expect(find.text('Kya madad karun?'), findsOneWidget);
    expect(find.text('GST simple shabdon mein samjhao'), findsOneWidget);
  });

  testWidgets('Typing and sending shows the question and a streamed answer',
      (tester) async {
    final gateway = await _openChat(tester);
    await tester.enterText(find.byKey(const Key('chat-input')), 'Hello');
    await tester.pump();
    await tester.tap(find.byKey(const Key('chat-send')));
    await tester.pump();

    expect(find.text('Hello'), findsOneWidget);
    expect(find.byKey(const Key('chat-stop')), findsOneWidget);
    expect(gateway.requests.single.lastUserText, 'Hello');

    gateway.last
      ..add(const AiStarted(AiEngine.gemini))
      ..add(const AiText('Hi **Baibhav**!'));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('Baibhav', findRichText: true), findsWidgets);

    await gateway.last.close();
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('chat-send')), findsOneWidget);
    expect(find.textContaining('Gemini'), findsWidgets);
  });

  testWidgets('A suggestion is sent with one tap', (tester) async {
    final gateway = await _openChat(tester);
    await tester.tap(find.byKey(const Key('suggestion-1')));
    await tester.pump();
    expect(gateway.requests.single.lastUserText, 'Explain GST in simple words');
  });

  testWidgets('Stop ends the answer and keeps the text', (tester) async {
    final gateway = await _openChat(tester);
    await tester.tap(find.byKey(const Key('suggestion-0')));
    await tester.pump();
    gateway.last.add(const AiText('Step one'));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.byKey(const Key('chat-stop')));
    await tester.pump();
    expect(find.textContaining('Stopped'), findsOneWidget);
    expect(find.text('Answer again'), findsOneWidget);
  });

  testWidgets('An error shows a Retry button that asks again', (tester) async {
    final gateway = await _openChat(tester);
    await tester.tap(find.byKey(const Key('suggestion-0')));
    await tester.pump();
    gateway.last.addError(
      const AiException(AiErrorKind.network, 'No internet connection.'),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('No internet connection.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('message-retry')));
    await tester.pump();
    expect(gateway.requests, hasLength(2));
  });

  testWidgets('Long press copies a message', (tester) async {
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
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    final gateway = await _openChat(tester);
    await tester.enterText(find.byKey(const Key('chat-input')), 'Copy me');
    await tester.pump();
    await tester.tap(find.byKey(const Key('chat-send')));
    await tester.pump();
    await gateway.last.close();
    await tester.pump();

    await tester.longPress(find.text('Copy me'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const Key('action-copy')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(copied, 'Copy me');
  });

  testWidgets('New chat clears the conversation after asking', (tester) async {
    final gateway = await _openChat(tester);
    await tester.tap(find.byKey(const Key('suggestion-2')));
    await tester.pump();
    await gateway.last.close();
    await tester.pump();

    await tester.tap(find.byKey(const Key('chat-new')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const Key('confirm-new-chat')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('chat-empty')), findsOneWidget);
  });

  testWidgets('The demo answer arrives on the Chat tab of the full app',
      (tester) async {
    await pumpAurixApp(
      tester,
      extra: [
        aiGatewayProvider.overrideWithValue(
          const DemoGateway(wordDelay: Duration(milliseconds: 1)),
        ),
      ],
    );
    await tester.tap(find.byKey(const Key('tab-chat')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('suggestion-0')));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(
      find.textContaining('chat screen is ready', findRichText: true),
      findsOneWidget,
    );
  });

  testWidgets('Without a key, the answer explains and offers Settings',
      (tester) async {
    await pumpAurixApp(tester);
    await tester.tap(find.byKey(const Key('tab-chat')));
    await settle(tester);
    expect(find.text('Offline · no AI key yet'), findsWidgets);
    await tester.tap(find.byKey(const Key('suggestion-0')));
    await settle(tester);
    expect(find.textContaining('free Gemini key in Settings'), findsWidgets);
    await tester.tap(find.byKey(const Key('message-settings')));
    await settle(tester);
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('With a Gemini key, Gemini answers live in the chat',
      (tester) async {
    final client = MockClient.streaming((request, _) async {
      return http.StreamedResponse(
        Stream.value(
          utf8.encode(
            'data: {"candidates":[{"content":{"parts":'
            '[{"text":"Gemini here!"}]}}]}\n\n',
          ),
        ),
        200,
      );
    });
    await pumpAurixApp(
      tester,
      secrets: MemorySecretStore({'ai.key.gemini': 'AIzaTESTKEY0000000000000'}),
      extra: [httpClientProvider.overrideWithValue(client)],
    );
    await tester.tap(find.byKey(const Key('tab-chat')));
    await settle(tester);
    expect(find.byKey(const Key('chat-status')), findsOneWidget);
    expect(find.text('Online · Gemini'), findsWidgets);
    await tester.tap(find.byKey(const Key('suggestion-1')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await settle(tester);
    expect(find.textContaining('Gemini here!', findRichText: true), findsOneWidget);
  });

  testWidgets('With no key, simple questions get an offline answer',
      (tester) async {
    await pumpAurixApp(tester);
    await tester.tap(find.byKey(const Key('tab-chat')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('chat-input')), '12 x 12');
    await tester.pump();
    await tester.tap(find.byKey(const Key('chat-send')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await settle(tester);
    expect(find.textContaining('144', findRichText: true), findsOneWidget);
    expect(find.textContaining('Offline answer'), findsOneWidget);
    expect(find.textContaining('Offline'), findsWidgets);
  });

  testWidgets('Home shows the AI brain status and opens Settings',
      (tester) async {
    await pumpAurixApp(tester);
    expect(find.text('Offline · no AI key yet'), findsOneWidget);
    await tester.tap(find.byKey(const Key('home-ai')));
    await settle(tester);
    expect(find.byType(SettingsScreen), findsOneWidget);
  });
}
