import 'package:aurix/features/whats_new/whats_new_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';

void main() {
  test('Every V2 item says what it does and where it is', () {
    expect(whatsNewV2.length, greaterThanOrEqualTo(18));
    for (final i in whatsNewV2) {
      expect(i.title, isNotEmpty);
      expect(i.text, isNotEmpty);
      expect(i.where, isNotEmpty);
    }
    expect({for (final i in whatsNewV2) i.title}.length, whatsNewV2.length,
        reason: 'no repeats');
  });

  testWidgets('More opens What\'s new', (tester) async {
    await pumpAurixApp(tester);
    await tester.tap(find.byKey(const Key('tab-more')));
    await settle(tester);
    await scrollTo(tester, find.byKey(const Key('more-whats-new')));
    await tester.tap(find.byKey(const Key('more-whats-new')));
    await settle(tester);
    expect(find.byType(WhatsNewScreen), findsOneWidget);
    expect(find.text('Add exams by chat'), findsOneWidget);
  });
}
