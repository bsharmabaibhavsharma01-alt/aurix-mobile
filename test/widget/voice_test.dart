import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/settings/app_language.dart';
import 'package:aurix/core/voice/voice.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aurix/features/chat/chat_screen.dart';
import 'package:aurix/features/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/fake_ai.dart';
import '../support/fake_voice.dart';

void main() {
  test('Spoken text has no Markdown, emojis or links', () {
    expect(
      speakableText('**Hi** 😀 see https://x.com\n- one'),
      isNot(contains('*')),
    );
    expect(
        speakableText('**Hi** 😀 see https://x.com'), isNot(contains('http')));
  });

  test('Voice language follows the app language in Auto', () {
    expect(VoiceLanguage.auto.localeFor(AppLanguage.hindi), 'hi-IN');
  });

  testWidgets('Speaking a question sends it to AURIX', (tester) async {
    final mic = FakeVoiceInput()
      ..script = const [
        HearLevel(0.6),
        HearPartial('Explain'),
        HearFinal('Explain GST'),
      ];
    final gateway = FakeGateway();
    await pumpScreen(
      tester,
      const ChatScreen(),
      prefs: const {...onboardedPrefs, 'settings.language': 'hi'},
      mic: mic,
      extra: [
        aiGatewayProvider.overrideWithValue(gateway),
      ],
    );
    await tester.tap(find.byKey(const Key('chat-mic')));
    await settle(tester);
    await settle(tester);
    expect(mic.locales.single, 'hi-IN');
    expect(gateway.requests.single.lastUserText, 'Explain GST');
  });

  testWidgets('With auto-send off, speech goes into the message box',
      (tester) async {
    final mic = FakeVoiceInput();
    await pumpScreen(
      tester,
      const ChatScreen(),
      prefs: const {...onboardedPrefs, 'voice.autoSend': false},
      mic: mic,
    );
    await tester.tap(find.byKey(const Key('chat-mic')));
    await settle(tester);
    expect(find.byKey(const Key('listening-sheet')), findsOneWidget);
    mic.current!.add(const HearPartial('kal ka'));
    await tester.pump();
    expect(find.text('kal ka'), findsOneWidget);
    mic.say('kal ka plan');
    await settle(tester);
    final field = tester.widget<TextField>(find.byKey(const Key('chat-input')));
    expect(field.controller!.text, 'kal ka plan');
  });

  testWidgets('A microphone problem is explained', (tester) async {
    final mic = FakeVoiceInput()
      ..script = const [
        HearError(HearProblem.noPermission, 'AURIX needs the microphone.'),
      ];
    await pumpScreen(
      tester,
      const ChatScreen(),
      mic: mic,
    );
    await tester.tap(find.byKey(const Key('chat-mic')));
    await settle(tester);
    expect(find.text('AURIX needs the microphone.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('listening-cancel')));
    await settle(tester);
    expect(find.byKey(const Key('listening-sheet')), findsNothing);
  });

  testWidgets('Answers can be read aloud, by tap or automatically',
      (tester) async {
    final speaker = FakeVoiceOutput();
    await pumpScreen(
      tester,
      const ChatScreen(),
      prefs: const {...onboardedPrefs, 'voice.readAloud': true},
      speaker: speaker,
      extra: [
        aiGatewayProvider.overrideWithValue(ScriptedGateway('**Namaste**!')),
      ],
    );
    await tester.tap(find.byKey(const Key('suggestion-0')));
    await settle(tester);
    expect(speaker.spoken.single.$1, 'Namaste!');

    final speak = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('speak-'),
    );
    await tester.tap(speak);
    await settle(tester);
    expect(speaker.stops, 1);
  });

  testWidgets('Voice settings are saved', (tester) async {
    await pumpScreen(tester, const SettingsScreen());
    final list = find
        .descendant(
          of: find.byKey(const Key('settings-list')),
          matching: find.byType(Scrollable),
        )
        .first;
    await scrollTo(tester, find.byKey(const Key('voice-readaloud')),
        scrollable: list);
    await tester.tap(find.byKey(const Key('voice-readaloud')));
    await scrollTo(tester, find.byKey(const Key('voice-lang-hindi')),
        scrollable: list);
    await tester.tap(find.byKey(const Key('voice-lang-hindi')));
    await settle(tester);
    final element = tester.element(find.byType(SettingsScreen));
    final voice =
        ProviderScope.containerOf(element).read(voiceSettingsProvider);
    expect(voice.readAloud, isTrue);
    expect(voice.language, VoiceLanguage.hindi);
  });
}
