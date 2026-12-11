import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/voice/voice.dart';
import 'package:aurix/features/chat/chat_controller.dart';
import 'package:aurix/features/voice/voice_mode_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/fake_ai.dart';
import '../support/fake_voice.dart';

String phase(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('voice-phase'))).data!;

ProviderContainer containerOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(VoiceModeScreen)));

void main() {
  testWidgets('Hands-free loop: listen, answer aloud, listen again',
      (tester) async {
    final mic = FakeVoiceInput();
    final speaker = FakeVoiceOutput();
    await pumpScreen(
      tester,
      const VoiceModeScreen(),
      mic: mic,
      speaker: speaker,
      extra: [
        aiGatewayProvider
            .overrideWithValue(ScriptedGateway('Kal **10 baje** meeting hai.')),
      ],
    );
    await settle(tester);
    expect(phase(tester), 'Listening…');
    expect(containerOf(tester).read(voiceModeActiveProvider), isTrue);

    mic.say('kal ka plan');
    await settle(tester);
    expect(phase(tester), 'AURIX is speaking');
    expect(speaker.spoken.single.$1, 'Kal 10 baje meeting hai.');
    final chat = containerOf(tester).read(chatProvider);
    expect(chat.messages.first.text, 'kal ka plan');

    speaker.finish();
    await settle(tester);
    expect(phase(tester), 'Listening…');
    expect(mic.locales.length, 2);
  });

  testWidgets('Saying "bas" pauses the loop until a tap', (tester) async {
    final mic = FakeVoiceInput();
    await pumpScreen(tester, const VoiceModeScreen(), mic: mic);
    await settle(tester);
    mic.say('bas');
    await settle(tester);
    expect(phase(tester), 'Tap to talk');
    await tester.tap(find.byKey(const Key('voice-orb')));
    await settle(tester);
    expect(phase(tester), 'Listening…');
  });

  testWidgets('Tapping while AURIX speaks interrupts it', (tester) async {
    final mic = FakeVoiceInput();
    final speaker = FakeVoiceOutput();
    await pumpScreen(
      tester,
      const VoiceModeScreen(),
      mic: mic,
      speaker: speaker,
      extra: [aiGatewayProvider.overrideWithValue(ScriptedGateway('Namaste'))],
    );
    await settle(tester);
    mic.say('hello');
    await settle(tester);
    expect(phase(tester), 'AURIX is speaking');
    await tester.tap(find.byKey(const Key('voice-orb')));
    await settle(tester);
    expect(speaker.stops, greaterThan(0));
    expect(phase(tester), 'Listening…');
  });

  testWidgets('A microphone problem shows and can be retried', (tester) async {
    final mic = FakeVoiceInput()
      ..script = const [
        HearError(HearProblem.noPermission, 'AURIX needs the microphone.'),
      ];
    await pumpScreen(tester, const VoiceModeScreen(), mic: mic);
    await settle(tester);
    expect(phase(tester), 'Voice problem');
    expect(find.text('AURIX needs the microphone.'), findsOneWidget);
    mic.script = null;
    await tester.tap(find.byKey(const Key('voice-orb')));
    await settle(tester);
    expect(phase(tester), 'Listening…');
  });

  testWidgets('Hindi voice mode and closing it', (tester) async {
    final mic = FakeVoiceInput();
    await pumpScreen(
      tester,
      const VoiceModeScreen(),
      mic: mic,
      prefs: const {...onboardedPrefs, 'voice.language': 'hindi'},
    );
    await settle(tester);
    expect(phase(tester), 'बोलिए…');
    expect(mic.locales.single, 'hi-IN');
    mic.current!.add(const HearLevel(0.8));
    await tester.pump();
    await tester.tap(find.byKey(const Key('voice-orb')));
    await settle(tester);
    expect(mic.stops, 1);
  });

  testWidgets('Chat header and Home open voice mode', (tester) async {
    await pumpAurixApp(tester);
    await tester.tap(find.byKey(const Key('quick-talk')));
    await settle(tester);
    expect(find.byType(VoiceModeScreen), findsOneWidget);
    await tester.tap(find.byKey(const Key('voice-done')));
    await settle(tester);
    expect(find.byType(VoiceModeScreen), findsNothing);

    await tester.tap(find.byKey(const Key('quick-chat')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('chat-voice-mode')));
    await settle(tester);
    expect(find.byType(VoiceModeScreen), findsOneWidget);
    await tester.tap(find.byKey(const Key('voice-close')));
    await settle(tester);
    expect(find.byKey(const Key('screen-chat')), findsOneWidget);
  });
}
