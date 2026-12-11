import 'package:aurix/core/security/secret_store.dart';
import 'package:aurix/features/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aurix/core/ai/http_support.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../support/app_harness.dart';

final Finder _list = find
    .descendant(
      of: find.byKey(const Key('settings-list')),
      matching: find.byType(Scrollable),
    )
    .first;

Future<void> _openSettings(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('home-settings')));
  await settle(tester);
  expect(find.byType(SettingsScreen), findsOneWidget);
}

void main() {
  testWidgets('First run shows the welcome, then Home greets by name',
      (tester) async {
    await pumpAurixApp(tester, prefs: const {});
    expect(find.byKey(const Key('screen-welcome')), findsOneWidget);

    await tester.enterText(
        find.byKey(const Key('welcome-name')), 'Baibhav Sharma');
    await scrollTo(tester, find.byKey(const Key('language-hinglish')));
    await tester.tap(find.byKey(const Key('language-hinglish')));
    await tester.pump();
    await scrollTo(tester, find.byKey(const Key('welcome-continue')));
    await tester.tap(find.byKey(const Key('welcome-continue')));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.byKey(const Key('home-screen')), findsOneWidget);
    final greeting =
        tester.widget<Text>(find.byKey(const Key('home-greeting')));
    expect(greeting.data, endsWith(', Baibhav'));
    expect(
      ['Suprabhat', 'Namaste', 'Shubh sandhya', 'Shubh ratri']
          .any((g) => greeting.data!.startsWith(g)),
      isTrue,
    );
  });

  testWidgets('Skipping the welcome goes straight to Home', (tester) async {
    await pumpAurixApp(tester, prefs: const {});
    await tester.tap(find.byKey(const Key('welcome-skip')));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const Key('home-screen')), findsOneWidget);
  });

  testWidgets('Name saved in Settings shows in the Home greeting',
      (tester) async {
    await pumpAurixApp(tester);
    await _openSettings(tester);

    await tester.enterText(find.byKey(const Key('settings-name')), 'Baibhav');
    await tester.pump();
    await tester.tap(find.byKey(const Key('settings-name-save')));
    await settle(tester);
    expect(find.text('Nice to meet you, Baibhav!'), findsOneWidget);

    await pressBack(tester);
    final greeting =
        tester.widget<Text>(find.byKey(const Key('home-greeting')));
    expect(greeting.data, endsWith(', Baibhav'));
  });

  testWidgets('Choosing Hindi changes the greeting to Hindi', (tester) async {
    await pumpAurixApp(tester);
    await _openSettings(tester);
    await tester.tap(find.byKey(const Key('language-hi')));
    await settle(tester);
    await pressBack(tester);

    final greeting =
        tester.widget<Text>(find.byKey(const Key('home-greeting')));
    expect(
      ['सुप्रभात', 'नमस्ते', 'शुभ संध्या', 'शुभ रात्रि'],
      contains(greeting.data),
    );
  });

  testWidgets('A Gemini key is saved encrypted, shown masked and removed',
      (tester) async {
    final secrets = MemorySecretStore();
    await pumpAurixApp(tester, secrets: secrets);
    await _openSettings(tester);
    await scrollTo(
      tester,
      find.byKey(const Key('key-status-gemini')),
      scrollable: _list,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('key-status-gemini')),
        matching: find.text('Not set'),
      ),
      findsOneWidget,
    );

    final field = find.byKey(const Key('key-field-gemini'));
    await scrollTo(tester, field, scrollable: _list);
    await tester.enterText(field, 'AIzaSyTESTKEY00000000000XYZ9');
    await tester.pump();
    await scrollTo(
      tester,
      find.byKey(const Key('key-save-gemini')),
      scrollable: _list,
    );
    await tester.tap(find.byKey(const Key('key-save-gemini')));
    await settle(tester);

    expect(secrets.values['ai.key.gemini'], 'AIzaSyTESTKEY00000000000XYZ9');
    expect(find.text('AIza••••••XYZ9'), findsOneWidget);
    expect(find.text('AIzaSyTESTKEY00000000000XYZ9'), findsNothing);

    await scrollTo(
      tester,
      find.byKey(const Key('key-remove-gemini')),
      scrollable: _list,
    );
    await tester.tap(find.byKey(const Key('key-remove-gemini')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('gate-confirm')));
    await settle(tester);
    expect(secrets.values.containsKey('ai.key.gemini'), isFalse);
    expect(find.byKey(const Key('key-field-gemini')), findsOneWidget);
  });

  testWidgets('A key with the wrong start gets a warning', (tester) async {
    await pumpAurixApp(tester);
    await _openSettings(tester);
    final field = find.byKey(const Key('key-field-groq'));
    await scrollTo(tester, field, scrollable: _list);
    await tester.enterText(field, 'AIzaSyTHISISAGEMINIKEY12345');
    await tester.pump();
    expect(find.textContaining('usually start with "gsk_"'), findsOneWidget);
  });

  testWidgets('More opens Settings', (tester) async {
    await pumpAurixApp(tester);
    await tester.tap(find.byKey(const Key('tab-more')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('more-settings')));
    await settle(tester);
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('Test checks a saved Gemini key with Google', (tester) async {
    final client = MockClient((request) async {
      expect(request.headers['x-goog-api-key'], 'AIzaTESTKEY0000000000000');
      return http.Response(
        '{"models":[{"name":"models/gemini-flash-latest",'
        '"supportedGenerationMethods":["generateContent"]}]}',
        200,
      );
    });
    await pumpAurixApp(
      tester,
      secrets: MemorySecretStore({'ai.key.gemini': 'AIzaTESTKEY0000000000000'}),
      extra: [httpClientProvider.overrideWithValue(client)],
    );
    await _openSettings(tester);
    await scrollTo(tester, find.byKey(const Key('key-test-gemini')),
        scrollable: _list);
    await tester.tap(find.byKey(const Key('key-test-gemini')));
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await settle(tester);
    expect(find.text('Key works'), findsOneWidget);
    expect(find.textContaining('gemini-flash-latest'), findsOneWidget);
  });
}
