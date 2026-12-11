import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/ai/persona.dart';
import 'package:aurix/features/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/fake_ai.dart';

final Finder _list = find
    .descendant(
      of: find.byKey(const Key('settings-list')),
      matching: find.byType(Scrollable),
    )
    .first;

Future<void> _tap(WidgetTester tester, String key) async {
  await scrollTo(tester, find.byKey(Key(key)), scrollable: _list);
  await tester.tap(find.byKey(Key(key)));
  await settle(tester);
}

void main() {
  testWidgets('Personality, reply language and notes reach the AI',
      (tester) async {
    final gateway = FakeGateway();
    await pumpAurixApp(
      tester,
      prefs: const {...onboardedPrefs, 'settings.name': 'Baibhav'},
      extra: [aiGatewayProvider.overrideWithValue(gateway)],
    );
    await tester.tap(find.byKey(const Key('home-settings')));
    await settle(tester);
    expect(find.byType(SettingsScreen), findsOneWidget);

    await _tap(tester, 'personality-coach');
    expect(find.text(Personality.coach.sample), findsOneWidget);
    await _tap(tester, 'length-short');
    await _tap(tester, 'reply-lang-hinglish');
    expect(find.text('Hindi in English letters'), findsOneWidget);
    await _tap(tester, 'persona-emojis');

    await scrollTo(tester, find.byKey(const Key('persona-about')),
        scrollable: _list);
    await tester.enterText(
      find.byKey(const Key('persona-about')),
      'I study ICSE Class 10.',
    );
    await tester.pump();
    await _tap(tester, 'persona-about-save');

    await pressBack(tester);
    await tester.tap(find.byKey(const Key('tab-chat')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('suggestion-0')));
    await tester.pump();

    final system = gateway.requests.single.system;
    expect(system, contains(Personality.coach.instruction));
    expect(system, contains(ReplyLength.short.instruction));
    expect(system, contains('Hinglish'));
    expect(system, contains('Do not use emojis.'));
    expect(system, contains('I study ICSE Class 10.'));
    expect(system, contains('Baibhav'));
  });
}
