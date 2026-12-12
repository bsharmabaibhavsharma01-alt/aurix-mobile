import 'package:aurix/features/help/help_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';

void main() {
  testWidgets('More opens Help; topics open and search narrows them',
      (tester) async {
    await pumpAurixApp(tester);
    await tester.tap(find.byKey(const Key('tab-more')));
    await settle(tester);
    await scrollTo(tester, find.byKey(const Key('more-help')));
    await tester.tap(find.byKey(const Key('more-help')));
    await settle(tester);
    expect(find.byType(HelpScreen), findsOneWidget);

    await tester.enterText(find.byKey(const Key('help-search')), 'routine');
    await settle(tester);
    await tester.tap(find.byKey(const Key('help-Routines')));
    await settle(tester);
    expect(find.text('"Run my morning routine"'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('help-search')), 'alarm');
    await settle(tester);
    expect(find.byKey(const Key('help-Reminders and alarms')), findsOneWidget);
    expect(find.byKey(const Key('help-Routines')), findsNothing);

    await tester.enterText(find.byKey(const Key('help-search')), 'zzzz');
    await settle(tester);
    expect(find.byKey(const Key('help-empty')), findsOneWidget);
  });

  test('Every topic says how to use it', () {
    for (final t in helpTopics) {
      expect(t.how, isNotEmpty, reason: t.title);
      expect(t.matches(''), isTrue);
    }
    expect(helpTopics.where((t) => t.matches('whatsapp')), isNotEmpty);
  });
}
