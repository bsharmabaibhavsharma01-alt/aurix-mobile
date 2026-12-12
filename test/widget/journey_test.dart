import 'dart:convert';

import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/ai/http_support.dart';
import 'package:aurix/core/study/focus_timer.dart';
import 'package:aurix/core/safety/safety.dart';
import 'package:aurix/core/security/secret_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../support/app_harness.dart';
import '../support/fake_ai.dart';
import '../support/fake_lock.dart';
import '../support/fake_reminders.dart';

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

  testWidgets('A study day: reminder by chat, a habit, a routine, app lock',
      (tester) async {
    final rings = FakeReminderScheduler();
    final lock = FakeDeviceAuth();
    await pumpAurixApp(
      tester,
      reminders: rings,
      lock: lock,
      extra: [aiGatewayProvider.overrideWithValue(FakeGateway())],
    );

    // A reminder by chat lands in Planner and is scheduled.
    await tester.tap(find.byKey(const Key('tab-chat')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('chat-input')),
        'remind me tomorrow at 5 pm to revise physics');
    await tester.pump();
    await tester.tap(find.byKey(const Key('chat-send')));
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await settle(tester);
    expect(
      rings.scheduled.values
          .any((r) => r.title.toLowerCase().contains('revise physics')),
      isTrue,
    );
    await tester.tap(find.byKey(const Key('tab-planner')));
    await settle(tester);
    expect(find.textContaining(RegExp('[Rr]evise physics')), findsWidgets);

    // A habit from More → Goals.
    await tester.tap(find.byKey(const Key('tab-more')));
    await settle(tester);
    await scrollTo(tester, find.byKey(const Key('more-goals')));
    await tester.tap(find.byKey(const Key('more-goals')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('goals-add')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('habit-name')), 'Read 20 pages');
    await tester.tap(find.byKey(const Key('habit-save')));
    await settle(tester);
    expect(find.text('Today: 0 of 1 done'), findsOneWidget);
    await pressBack(tester);

    // A Study session routine, run from its screen.
    await scrollTo(tester, find.byKey(const Key('more-routines')));
    await tester.tap(find.byKey(const Key('more-routines')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('routines-add')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('routine-template-1')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('routine-save')));
    await settle(tester);
    await tester.tap(find.byWidgetPredicate((w) =>
        w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith('routine-run-')));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.textContaining('Focus timer started'), findsOneWidget);
    expect(rings.scheduled.containsKey(focusNotifyId), isTrue);
    await pressBack(tester);
    await pressBack(tester);

    // App lock on, then leave and come back.
    await tester.tap(find.byKey(const Key('tab-home')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('home-settings')));
    await settle(tester);
    final list = find
        .descendant(
          of: find.byKey(const Key('settings-list')),
          matching: find.byType(Scrollable),
        )
        .first;
    await scrollTo(tester, find.byKey(const Key('lock-enabled')),
        scrollable: list);
    await tester.tap(find.byKey(const Key('lock-enabled')));
    await settle(tester);
    lock.passes = false;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(find.byKey(const Key('lock-screen')), findsOneWidget);
    lock.passes = true;
    await tester.tap(find.byKey(const Key('lock-unlock')));
    await settle(tester);
    expect(find.byKey(const Key('lock-screen')), findsNothing);
  });
}
