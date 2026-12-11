import 'package:aurix/core/agent/agent.dart';
import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/planner/planner.dart';
import 'package:aurix/features/agent/agent_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/fake_ai.dart';

final now = DateTime(2026, 12, 11, 10);

void main() {
  testWidgets('Goal → plan → untick one → run the rest', (tester) async {
    final store = InMemoryPlannerStore();
    await pumpScreen(
      tester,
      const AgentScreen(),
      planner: store,
      extra: [
        agentClockProvider.overrideWithValue(() => now),
        plannerClockProvider.overrideWithValue(() => now),
        aiGatewayProvider.overrideWithValue(
          ScriptedGateway(
            '{"summary":"Revision plan","steps":['
            '{"action":"task","text":"Make a timetable","when":"2026-12-11"},'
            '{"action":"reminder","text":"Revise maths","when":"2026-12-11T18:00"},'
            '{"action":"note","text":"Sleep well"}]}',
          ),
        ),
      ],
    );
    await tester.tap(find.byKey(const Key('agent-plan')));
    await settle(tester);
    expect(find.text('Write'), findsNothing);
    expect(find.byKey(const Key('agent-step-0')), findsNothing);

    await tester.tap(find.byKey(const Key('agent-example-0')));
    await tester.tap(find.byKey(const Key('agent-plan')));
    await settle(tester);
    expect(find.text('Revision plan'), findsOneWidget);
    expect(find.text('Revise maths'), findsOneWidget);
    expect(find.textContaining('Today, 6:00 PM'), findsOneWidget);

    await scrollTo(tester, find.byKey(const Key('agent-step-0')));
    await tester.tap(find.text('Make a timetable'));
    await tester.pump();
    await scrollTo(tester, find.byKey(const Key('agent-run')));
    expect(find.text('Do 2 selected steps'), findsOneWidget);
    await tester.tap(find.byKey(const Key('agent-run')));
    await settle(tester);
    expect(store.items.single.title, 'Revise maths');
    expect(find.text('✓ Added to Planner.'), findsOneWidget);
    expect(find.text('✓ Sleep well'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('Emergency stop keeps the agent from acting', (tester) async {
    await pumpScreen(
      tester,
      const AgentScreen(),
      prefs: const {'settings.onboarded': true, 'safety.emergencyStop': true},
      extra: [
        aiGatewayProvider.overrideWithValue(
          ScriptedGateway('{"steps":[{"action":"note","text":"Hi"}]}'),
        ),
      ],
    );
    await tester.enterText(find.byKey(const Key('agent-goal')), 'anything');
    await tester.tap(find.byKey(const Key('agent-plan')));
    await settle(tester);
    await scrollTo(tester, find.byKey(const Key('agent-run')));
    await tester.tap(find.byKey(const Key('agent-run')));
    await settle(tester);
    expect(find.byKey(const Key('agent-error')), findsOneWidget);
  });
}
