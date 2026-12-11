import 'dart:convert';

import 'package:aurix/core/ai/http_support.dart';
import 'package:aurix/core/safety/safety.dart';
import 'package:aurix/core/security/secret_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../support/app_harness.dart';

/// A first day with AURIX, end to end: welcome, add a key, chat with
/// (mocked) Gemini, find the chat in History, delete it safely.
void main() {
  testWidgets('First day with AURIX', (tester) async {
    final client = MockClient.streaming((request, _) async {
      if (request.method == 'GET') {
        return http.StreamedResponse(
          Stream.value(utf8.encode(
            '{"models":[{"name":"models/gemini-flash-latest",'
            '"supportedGenerationMethods":["generateContent"]}]}',
          )),
          200,
        );
      }
      return http.StreamedResponse(
        Stream.value(utf8.encode(
          'data: {"candidates":[{"content":{"parts":'
          '[{"text":"GST ek tax hai jo goods aur services pe lagta hai."}]}}]}\n\n',
        )),
        200,
      );
    });
    final secrets = MemorySecretStore();
    final audit = MemoryAuditLog();
    await pumpAurixApp(
      tester,
      prefs: const {},
      secrets: secrets,
      audit: audit,
      extra: [httpClientProvider.overrideWithValue(client)],
    );

    // Welcome.
    await tester.enterText(find.byKey(const Key('welcome-name')), 'Baibhav');
    await scrollTo(tester, find.byKey(const Key('language-hinglish')));
    await tester.tap(find.byKey(const Key('language-hinglish')));
    await scrollTo(tester, find.byKey(const Key('welcome-continue')));
    await tester.tap(find.byKey(const Key('welcome-continue')));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 600));

    // Add a Gemini key from the Home AI card.
    await scrollTo(tester, find.byKey(const Key('home-ai')));
    await tester.tap(find.byKey(const Key('home-ai')));
    await settle(tester);
    final list = find
        .descendant(
          of: find.byKey(const Key('settings-list')),
          matching: find.byType(Scrollable),
        )
        .first;
    await scrollTo(tester, find.byKey(const Key('key-field-gemini')),
        scrollable: list);
    await tester.enterText(
      find.byKey(const Key('key-field-gemini')),
      'AIzaJOURNEYKEY00000000000',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await settle(tester);
    expect(secrets.values['ai.key.gemini'], 'AIzaJOURNEYKEY00000000000');
    await pressBack(tester);

    // Chat.
    await tester.tap(find.byKey(const Key('tab-chat')));
    await settle(tester);
    expect(find.text('Kya madad karun, Baibhav?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('suggestion-1')));
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await settle(tester);
    expect(find.textContaining('GST ek tax hai', findRichText: true),
        findsOneWidget);

    // History, then a safe delete.
    await tester.tap(find.byKey(const Key('chat-history')));
    await settle(tester);
    final item = find.text('GST simple shabdon mein samjhao');
    expect(item, findsOneWidget);
    await tester.longPress(item);
    await settle(tester);
    await tester.tap(find.byKey(const Key('history-delete')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('gate-confirm')));
    await settle(tester);
    expect(find.byKey(const Key('history-empty')), findsOneWidget);
    expect(audit.records.first.action, 'deleteData');
    expect(audit.records.first.decision, 'approved');
  });
}
