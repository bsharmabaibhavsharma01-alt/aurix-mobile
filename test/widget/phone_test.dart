import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/phone/app_shortcuts.dart';
import 'package:aurix/core/phone/contacts.dart';
import 'package:aurix/core/research/links.dart';
import 'package:aurix/features/chat/chat_screen.dart';
import 'package:aurix/features/voice/voice_mode_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/fake_ai.dart';
import '../support/fake_contacts.dart';
import '../support/fake_voice.dart';

class FakeLinks implements LinkOpener {
  final List<Uri> opened = [];

  @override
  Future<bool> open(Uri url) async {
    opened.add(url);
    return true;
  }
}

Future<void> say(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const Key('chat-input')), text);
  await tester.pump();
  await tester.tap(find.byKey(const Key('chat-send')));
  await settle(tester);
}

void main() {
  testWidgets('"call …" opens the dialer only after Open and the check',
      (tester) async {
    final links = FakeLinks();
    await pumpScreen(
      tester,
      const ChatScreen(),
      extra: [linkOpenerProvider.overrideWithValue(links)],
    );
    await say(tester, 'call 98765 43210');
    expect(find.byKey(const Key('phone-offer')), findsOneWidget);
    expect(links.opened, isEmpty);
    await tester.tap(find.byKey(const Key('phone-offer-open')));
    await settle(tester);
    expect(find.textContaining('you press Call'), findsWidgets);
    await tester.tap(find.byKey(const Key('gate-confirm')));
    await settle(tester);
    expect(links.opened.single.toString(), 'tel:9876543210');
    expect(find.byKey(const Key('phone-offer')), findsNothing);
  });

  testWidgets('"No" or "Cancel" opens nothing', (tester) async {
    final links = FakeLinks();
    await pumpScreen(
      tester,
      const ChatScreen(),
      extra: [linkOpenerProvider.overrideWithValue(links)],
    );
    await say(tester, 'whatsapp karo: running late');
    await tester.tap(find.byKey(const Key('phone-offer-no')));
    await settle(tester);
    await say(tester, 'sms 9876543210 hello');
    await tester.tap(find.byKey(const Key('phone-offer-open')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('gate-cancel')));
    await settle(tester);
    expect(links.opened, isEmpty);
  });

  testWidgets('An answer can be shared', (tester) async {
    final sharer = RecordingSharer();
    await pumpScreen(
      tester,
      const ChatScreen(),
      sharer: sharer,
      extra: [
        aiGatewayProvider.overrideWithValue(ScriptedGateway('**Hi** there'))
      ],
    );
    await say(tester, 'hello');
    final share = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('share-'),
    );
    await tester.tap(share);
    await settle(tester);
    expect(sharer.shared.single, 'Hi there');
  });

  testWidgets('App icon shortcuts open screens', (tester) async {
    final shortcuts = NoShortcuts();
    await pumpAurixApp(tester, shortcuts: shortcuts);
    shortcuts.open!('/voice');
    await settle(tester);
    expect(find.byType(VoiceModeScreen), findsOneWidget);
    expect(appShortcutRoutes.keys,
        containsAll(['talk', 'chat', 'planner', 'focus']));
  });

  testWidgets('In voice mode a spoken "call …" shows an Open button',
      (tester) async {
    final mic = FakeVoiceInput();
    final links = FakeLinks();
    await pumpScreen(
      tester,
      const VoiceModeScreen(),
      mic: mic,
      extra: [linkOpenerProvider.overrideWithValue(links)],
    );
    await settle(tester);
    mic.say('call 112');
    await settle(tester);
    await tester.tap(find.byKey(const Key('voice-phone-open')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('gate-confirm')));
    await settle(tester);
    expect(links.opened.single.toString(), 'tel:112');
  });

  testWidgets('"call Papa" finds the number in contacts and offers it',
      (tester) async {
    final links = FakeLinks();
    await pumpScreen(
      tester,
      const ChatScreen(),
      contacts: FakeContactBook(const [
        PhoneContact('Papa', ['+91 98765 43210']),
        PhoneContact('Rahul Sharma', ['9811111111']),
        PhoneContact('Rahul Verma', ['9822222222']),
      ]),
      extra: [linkOpenerProvider.overrideWithValue(links)],
    );
    await say(tester, 'Papa ko call karo');
    expect(find.byKey(const Key('phone-offer')), findsOneWidget);
    expect(find.textContaining('Call Papa (+919876543210)'), findsWidgets);
    await tester.tap(find.byKey(const Key('phone-offer-open')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('gate-confirm')));
    await settle(tester);
    expect(links.opened.single.toString(), 'tel:+919876543210');

    await say(tester, 'call Rahul');
    expect(find.textContaining('More than one contact', findRichText: true),
        findsOneWidget);
    await say(tester, 'call Zara');
    expect(find.textContaining('No contact named', findRichText: true),
        findsOneWidget);
  });

  testWidgets('Without contacts permission AURIX asks for the number',
      (tester) async {
    await pumpScreen(
      tester,
      const ChatScreen(),
      contacts: FakeContactBook(const [], false),
    );
    await say(tester, 'call Papa');
    expect(find.textContaining('permission to read your contacts',
        findRichText: true), findsOneWidget);
    expect(find.byKey(const Key('phone-offer')), findsNothing);
  });
}
