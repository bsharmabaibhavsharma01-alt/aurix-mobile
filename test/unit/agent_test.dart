import 'package:aurix/core/agent/agent.dart';
import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/ai/ai_types.dart';
import 'package:aurix/core/memory/memory.dart';
import 'package:aurix/core/planner/planner.dart';
import 'package:aurix/core/planner/reminders.dart';
import 'package:aurix/core/safety/safety.dart';
import 'package:aurix/core/settings/settings_controller.dart';
import 'package:aurix/core/study/ai_study.dart';
import 'package:aurix/core/study/flashcards.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_ai.dart';
import '../support/fake_reminders.dart';

final now = DateTime(2026, 12, 11, 10);

const _reply = '''Sure! {"summary": "A two-week revision plan.", "steps": [
 {"action": "reminder", "text": "Revise Physics", "when": "2026-12-12T18:00", "repeat": "daily"},
 {"action": "task", "text": "Make a timetable", "when": "2026-12-11"},
 {"action": "alarm", "text": "Wake up", "when": "2026-12-12T05:30"},
 {"action": "reminder", "text": "Old", "when": "2026-12-10T09:00"},
 {"action": "send_email", "text": "Mail teacher"},
 {"action": "remember", "text": "Preboards start 4 January"},
 {"action": "flashcards", "text": "Physics: Force"},
 {"action": "note", "text": "Sleep 8 hours"},
 {"action": "task", "text": ""}
]}''';

void main() {
  test('The prompt lists only in-app actions and today', () {
    final p = agentPrompt('Plan revision', now);
    expect(p, contains('Friday 2026-12-11'));
    expect(p, contains('Never plan to send, call, pay'));
    expect(p, contains('Goal (from the user): Plan revision'));
  });

  test('Plans are checked: unknown actions and past times are dropped', () {
    final plan = parseAgentPlan('g', _reply, now);
    expect(plan.summary, 'A two-week revision plan.');
    expect(plan.steps.map((s) => s.action), [
      AgentAction.reminder,
      AgentAction.task,
      AgentAction.alarm,
      AgentAction.remember,
      AgentAction.flashcards,
      AgentAction.note,
    ]);
    expect(plan.steps.first.repeat, RepeatRule.daily);
    expect(plan.steps.first.when, DateTime(2026, 12, 12, 18));
    expect(plan.steps[1].hasTime, isFalse);
    expect(parseAgentPlan('g', 'no json', now).steps, isEmpty);
  });

  test('No AI key or a useless reply gives a clear message', () async {
    expect(
      () => makeAgentPlan(
          ScriptedGateway('hi', engine: AiEngine.offline), 'goal', now),
      throwsA(isA<StudyAiException>()),
    );
    expect(
      () => makeAgentPlan(ScriptedGateway('{"steps": []}'), 'goal', now),
      throwsA(isA<StudyAiException>()),
    );
  });

  test('Approved steps run through the planner, memory and flashcards',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final planner = InMemoryPlannerStore();
    final rings = FakeReminderScheduler();
    final memories = InMemoryMemoryStore();
    final cards = InMemoryFlashcardStore();
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        plannerStoreProvider.overrideWithValue(planner),
        plannerClockProvider.overrideWithValue(() => now),
        reminderSchedulerProvider.overrideWithValue(rings),
        memoryStoreProvider.overrideWithValue(memories),
        flashcardStoreProvider.overrideWithValue(cards),
        auditLogProvider.overrideWithValue(MemoryAuditLog()),
        aiGatewayProvider.overrideWithValue(
          ScriptedGateway('[{"front":"Unit of force","back":"Newton"}]'),
        ),
      ],
    );
    addTearDown(c.dispose);
    final plan = parseAgentPlan('g', _reply, now);
    final runner = c.read(agentRunnerProvider);
    final results = [for (final s in plan.steps) await runner.run(s)];
    expect(results.every((r) => r.ok), isTrue,
        reason: '${results.map((r) => r.message)}');
    expect(planner.items.map((i) => i.title),
        ['Revise Physics', 'Make a timetable', 'Wake up']);
    expect(rings.scheduled, hasLength(2));
    expect(memories.items.single.text, 'Preboards start 4 January');
    expect(cards.deckList.single.name, 'Physics: Force');
    expect(results.last.message, 'Sleep 8 hours');
  });
}
