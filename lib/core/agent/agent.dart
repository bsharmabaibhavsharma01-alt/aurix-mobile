import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ai/ai_gateway.dart';
import '../ai/ai_types.dart';
import '../memory/memory.dart';
import '../planner/planner.dart';
import '../planner/reminders.dart';
import '../research/research.dart';
import '../safety/safety.dart';
import '../study/ai_study.dart';
import '../study/flashcards.dart';

/// What one agent step does. Only actions inside AURIX: nothing is sent,
/// bought or shared, so a plan can never reach another person.
enum AgentAction {
  task('Add a task'),
  reminder('Set a reminder'),
  alarm('Set an alarm'),
  remember('Remember'),
  flashcards('Make flashcards'),
  research('Search the web'),
  note('Note');

  const AgentAction(this.label);
  final String label;

  static AgentAction? fromName(String? name) {
    for (final a in values) {
      if (a.name == name) return a;
    }
    return null;
  }
}

@immutable
class AgentStep {
  const AgentStep({
    required this.action,
    required this.text,
    this.when,
    this.hasTime = false,
    this.repeat = RepeatRule.none,
  });

  final AgentAction action;

  /// Title, fact, topic, question or note.
  final String text;
  final DateTime? when;
  final bool hasTime;
  final RepeatRule repeat;
}

@immutable
class AgentPlan {
  const AgentPlan(
      {required this.goal, required this.summary, required this.steps});

  final String goal;
  final String summary;
  final List<AgentStep> steps;
}

/// Most steps in one plan.
const maxAgentSteps = 12;

String agentPrompt(String goal, DateTime now) {
  String two(int n) => n.toString().padLeft(2, '0');
  final today = '${now.year}-${two(now.month)}-${two(now.day)}';
  const days = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday'
  ];
  return 'Today is ${days[now.weekday - 1]} $today, time '
      '${two(now.hour)}:${two(now.minute)}. Make a short plan of steps AURIX '
      'can do inside the app for this goal. Allowed actions only:\n'
      '- "task": a to-do; "when" is a date (YYYY-MM-DD) or empty\n'
      '- "reminder": rings at "when" (YYYY-MM-DDTHH:MM, in the future); '
      '"repeat" is none, daily, weekdays or weekly\n'
      '- "alarm": rings loudly at "when" (YYYY-MM-DDTHH:MM)\n'
      '- "remember": a lasting fact about the user that they stated\n'
      '- "flashcards": "text" is a study topic to make a deck for\n'
      '- "research": "text" is a question to search the web for\n'
      '- "note": advice to show the user (nothing is done)\n'
      'At most $maxAgentSteps steps. Never plan to send, call, pay, buy, '
      'share or delete anything. Reply with JSON only: {"summary": one '
      'sentence, "steps": [{"action": ..., "text": ..., "when": ..., '
      '"repeat": ...}]}.\n\nGoal (from the user): $goal';
}

DateTime? _parseWhen(Object? v) {
  if (v is! String || v.trim().isEmpty) return null;
  return DateTime.tryParse(v.trim());
}

/// Reads and checks a plan from the AI's reply. Unknown actions, empty
/// texts and reminders in the past are dropped.
AgentPlan parseAgentPlan(String goal, String reply, DateTime now) {
  final start = reply.indexOf('{');
  final end = reply.lastIndexOf('}');
  Map<String, Object?> json = const {};
  if (start >= 0 && end > start) {
    try {
      final v = jsonDecode(reply.substring(start, end + 1));
      if (v is Map<String, Object?>) json = v;
    } catch (_) {}
  }
  final steps = <AgentStep>[];
  final raw = json['steps'];
  if (raw is List) {
    for (final s in raw) {
      if (s is! Map || steps.length >= maxAgentSteps) continue;
      final action = AgentAction.fromName(s['action']?.toString());
      final text = s['text']?.toString().trim() ?? '';
      if (action == null || text.isEmpty) continue;
      final whenText = s['when']?.toString() ?? '';
      final when = _parseWhen(whenText);
      final hasTime = whenText.contains('T') || whenText.contains(' ');
      final repeat = RepeatRule.fromName(s['repeat']?.toString());
      if (action == AgentAction.reminder || action == AgentAction.alarm) {
        if (when == null || !hasTime) continue;
        if (repeat == RepeatRule.none && !when.isAfter(now)) continue;
      }
      steps.add(
        AgentStep(
          action: action,
          text: text.length > 200 ? text.substring(0, 200) : text,
          when: action == AgentAction.task ||
                  action == AgentAction.reminder ||
                  action == AgentAction.alarm
              ? when
              : null,
          hasTime: hasTime,
          repeat: repeat,
        ),
      );
    }
  }
  return AgentPlan(
    goal: goal,
    summary: json['summary']?.toString().trim() ?? '',
    steps: steps,
  );
}

Future<AgentPlan> makeAgentPlan(
  AiGateway gateway,
  String goal,
  DateTime now,
) async {
  final (text, engine) = await askOnce(
    gateway,
    'You are AURIX\'s planning agent. You turn a goal into a few concrete '
    'steps the app can do. Reply with JSON only.',
    agentPrompt(goal, now),
  );
  if (engine == AiEngine.offline || engine == AiEngine.demo) {
    throw const StudyAiException(
      'The task agent needs Gemini or Groq. Add a free key in Settings.',
    );
  }
  final plan = parseAgentPlan(goal, text, now);
  if (plan.steps.isEmpty) {
    throw const StudyAiException(
      'AURIX could not turn this into steps. Try saying it more simply.',
    );
  }
  return plan;
}

/// What happened when a step ran.
@immutable
class StepResult {
  const StepResult(this.ok, this.message);
  final bool ok;
  final String message;
}

final agentClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Runs the steps the user approved, one by one.
class AgentRunner {
  AgentRunner(this.ref);

  final Ref ref;

  Future<StepResult> run(AgentStep step) async {
    try {
      switch (step.action) {
        case AgentAction.task:
        case AgentAction.reminder:
        case AgentAction.alarm:
          final planner = ref.read(plannerProvider.notifier);
          final kind = switch (step.action) {
            AgentAction.alarm => PlanKind.alarm,
            AgentAction.reminder => PlanKind.reminder,
            _ => PlanKind.task,
          };
          final when = step.when;
          final item = planner.draft(
            step.text,
            kind: kind,
            due: when == null
                ? null
                : (step.hasTime
                    ? when
                    : DateTime(when.year, when.month, when.day)),
            hasTime: step.hasTime && when != null,
            repeat: step.repeat,
          );
          final ring = await planner.add(item);
          return switch (ring) {
            RingResult.blocked => const StepResult(
                false, 'Saved, but ringing is blocked in Safety.'),
            RingResult.notAllowed =>
              const StepResult(false, 'Saved, but notifications are off.'),
            RingResult.past =>
              const StepResult(false, 'Saved, but the time has passed.'),
            _ => const StepResult(true, 'Added to Planner.'),
          };
        case AgentAction.remember:
          final d = await ref.read(safetyProvider.notifier).check(
                ActionKind.rememberFacts,
                detail: step.text,
                ask: (_, __) async => true,
              );
          if (!passed(d)) {
            return const StepResult(false, 'Remembering is blocked in Safety.');
          }
          if (!ref.read(memoryEnabledProvider)) {
            return const StepResult(false, 'Memory is off.');
          }
          final saved =
              await ref.read(memoriesProvider.notifier).add(step.text);
          return StepResult(
              true, saved == null ? 'Already remembered.' : 'Remembered.');
        case AgentAction.flashcards:
          final pairs = await generateCards(
            ref.read(aiGatewayProvider),
            topic: step.text,
          );
          final cards = ref.read(flashcardsProvider.notifier);
          final deck = await cards.addDeck(step.text);
          final n = await cards.addCards(deck.id, pairs);
          return StepResult(true, 'Deck made with $n cards.');
        case AgentAction.research:
          final answer = await ref.read(webResearcherProvider).ask(step.text);
          return StepResult(true, answer.text);
        case AgentAction.note:
          return StepResult(true, step.text);
      }
    } on StudyAiException catch (e) {
      return StepResult(false, e.message);
    } on AiException catch (e) {
      return StepResult(false, e.message);
    } catch (_) {
      return const StepResult(false, 'This step failed.');
    }
  }
}

final agentRunnerProvider = Provider<AgentRunner>(AgentRunner.new);
