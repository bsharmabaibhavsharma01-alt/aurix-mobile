import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/safety/safety.dart';
import 'package:aurix/features/safety/audit_screen.dart';
import 'package:aurix/features/safety/safety_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/fake_ai.dart';

void main() {
  testWidgets('Emergency stop pauses AURIX everywhere', (tester) async {
    final gateway = FakeGateway();
    await pumpAurixApp(
      tester,
      extra: [aiGatewayProvider.overrideWithValue(gateway)],
    );
    await tester.tap(find.byKey(const Key('tab-more')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('more-safety')));
    await settle(tester);
    expect(find.byType(SafetyScreen), findsOneWidget);

    await tester.tap(find.byKey(const Key('safety-stop')));
    await settle(tester);
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await settle(tester);
    expect(find.textContaining('ON: AURIX answers nothing'), findsOneWidget);

    await pressBack(tester);
    await tester.tap(find.byKey(const Key('tab-chat')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('suggestion-0')));
    await settle(tester);
    expect(gateway.requests, isEmpty);
    // The chat answers with a stop notice. (A stop banner with similar words
    // can also be on screen, so check the chat message itself.)
    final notice = find.byKey(const Key('message-error'));
    expect(notice, findsOneWidget);
    expect(
      tester.widget<Text>(notice).data,
      contains('Emergency stop is on'),
    );

    await tester.tap(find.byKey(const Key('tab-home')));
    await settle(tester);
    expect(find.byKey(const Key('home-stop-banner')), findsOneWidget);
  });

  testWidgets('A locked level cannot be chosen; others can', (tester) async {
    final audit = MemoryAuditLog();
    await pumpScreen(tester, const SafetyScreen(), audit: audit);
    await settle(tester);
    final list = find
        .descendant(
          of: find.byKey(const Key('safety-list')),
          matching: find.byType(Scrollable),
        )
        .first;
    await scrollTo(tester, find.byKey(const Key('level-openLink-blocked')),
        scrollable: list);
    await tester.tap(find.byKey(const Key('level-openLink-blocked')));
    await settle(tester);
    expect(audit.records.first.detail, 'openLink');

    await scrollTo(tester, find.byKey(const Key('level-payment-safe')),
        scrollable: list);
    await tester.tap(find.byKey(const Key('level-payment-safe')));
    await settle(tester);
    expect(audit.records, hasLength(1));
  });

  testWidgets('The audit log shows decisions in plain words', (tester) async {
    final audit = MemoryAuditLog();
    await audit.add(AuditRecord(
      at: DateTime(2026, 12, 11, 9),
      action: 'payment',
      level: 'blocked',
      decision: 'blocked',
    ));
    await pumpScreen(tester, const AuditScreen(), audit: audit);
    await settle(tester);
    expect(find.text('Pay or spend money'), findsOneWidget);
    expect(find.text('blocked'), findsOneWidget);
    await tester.tap(find.byKey(const Key('audit-clear')));
    await settle(tester);
    expect(find.text('Pay or spend money'), findsNothing);
    expect(find.text('Audit log'), findsWidgets);
  });
}
