import 'package:aurix/core/diagnostics/problem_log.dart';
import 'package:aurix/features/diagnostics/problems_screen.dart';
import 'package:aurix/features/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';

void main() {
  testWidgets('Settings opens the problem log; report and clear work',
      (tester) async {
    final sharer = RecordingSharer();
    await pumpAurixApp(tester, sharer: sharer);
    await tester.tap(find.byKey(const Key('home-settings')));
    await settle(tester);
    final c = ProviderScope.containerOf(
        tester.element(find.byType(SettingsScreen)));
    final list = find
        .descendant(
          of: find.byKey(const Key('settings-list')),
          matching: find.byType(Scrollable),
        )
        .first;
    await scrollTo(tester, find.byKey(const Key('settings-problems')),
        scrollable: list);
    await tester.tap(find.byKey(const Key('settings-problems')));
    await settle(tester);
    expect(find.byType(ProblemsScreen), findsOneWidget);
    expect(find.byKey(const Key('problems-empty')), findsOneWidget);

    await tester.runAsync(
        () => c.read(problemLogProvider).add(StateError('Chat crashed')));
    await tester.pump();
    expect(find.textContaining('Chat crashed'), findsOneWidget);

    await tester.tap(find.byKey(const Key('problems-share')));
    await settle(tester);
    if (find.byKey(const Key('gate-confirm')).evaluate().isNotEmpty) {
      await tester.tap(find.byKey(const Key('gate-confirm')));
      await settle(tester);
    }
    expect(sharer.shared.single, contains('Chat crashed'));
    expect(sharer.shared.single, startsWith('AURIX problem report'));

    await tester.tap(find.byKey(const Key('problems-clear')));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
    expect(find.byKey(const Key('problems-empty')), findsOneWidget);
  });
}
