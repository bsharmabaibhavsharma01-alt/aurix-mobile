import 'package:aurix/core/planner/planner.dart';
import 'package:aurix/core/settings/settings_controller.dart';
import 'package:aurix/core/widgets_home/home_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';

class RecordingWidgetSync implements WidgetSync {
  final List<WidgetSummary> pushed = [];

  @override
  Future<void> push(WidgetSummary summary) async => pushed.add(summary);
}

void main() {
  testWidgets('The home-screen widget gets a new summary when plans change',
      (tester) async {
    final sync = RecordingWidgetSync();
    final now = DateTime(2026, 12, 12, 9);
    await pumpAurixApp(tester, extra: [
      widgetSyncProvider.overrideWithValue(sync),
      plannerClockProvider.overrideWithValue(() => now),
    ]);
    expect(sync.pushed, isNotEmpty, reason: 'sent once at start');
    final c = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
    await tester.runAsync(() async {
      final p = c.read(plannerProvider.notifier);
      await p.add(p.draft('Revise physics', due: DateTime(2026, 12, 12)));
    });
    await tester.pump();
    expect(sync.pushed.last.lines.first, 'Revise physics');
  });

  testWidgets('The real sync saves the text the widget reads', (tester) async {
    await pumpAurixApp(tester);
    final c = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
    await tester.runAsync(() => c
        .read(widgetSyncProvider)
        .push(const WidgetSummary('Today, 1 item', ['Buy pens'])));
    final prefs = c.read(sharedPreferencesProvider);
    expect(prefs.getString('widget.lines'), 'Buy pens');
    expect(prefs.getString('widget.title'), 'Today, 1 item');
  });
}
