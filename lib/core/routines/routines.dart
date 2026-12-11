import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../goals/goals.dart';
import '../planner/planner.dart';
import '../planner/reminders.dart';
import '../research/news.dart';
import '../safety/safety.dart';
import '../settings/settings_controller.dart';
import '../study/focus_timer.dart';
import '../voice/voice.dart';

/// What one step of a routine does. Every step stays inside AURIX: a
/// routine can never send, call, pay, share or delete.
enum StepKind {
  say('Say something', Icons.record_voice_over_outlined, 'Message'),
  plan("Today's plan", Icons.today_outlined, null),
  habits('Habits left today', Icons.flag_outlined, null),
  addTask('Add a task for today', Icons.add_task, 'Task'),
  focus('Start a focus session', Icons.timer_outlined, null),
  news('Top headlines', Icons.newspaper_outlined, null),
  open('Open a screen', Icons.open_in_new, null);

  const StepKind(this.label, this.icon, this.textLabel);

  final String label;
  final IconData icon;

  /// Label of the text box this step needs; null when it needs none.
  final String? textLabel;

  static StepKind? fromName(String? name) =>
      StepKind.values.where((k) => k.name == name).firstOrNull;
}

/// Screens a routine may open (key → title, route).
const routineScreens = <String, (String, String)>{
  'planner': ('Planner', '/planner'),
  'study': ('Study and focus', '/study'),
  'goals': ('Goals and habits', '/goals'),
  'news': ('News', '/research?tab=news'),
  'chat': ('Chat', '/chat'),
  'voice': ('Voice mode', '/voice'),
};

@immutable
class RoutineStep {
  const RoutineStep(this.kind, [this.text = '']);

  final StepKind kind;

  /// The message (say), task title (addTask), topic (news) or screen
  /// key (open).
  final String text;

  String get summary => switch (kind) {
        StepKind.say => 'Say: "$text"',
        StepKind.addTask => 'Add task: $text',
        StepKind.news => 'Headlines: ${_topic(text).label}',
        StepKind.open => 'Open ${routineScreens[text]?.$1 ?? 'Planner'}',
        _ => kind.label,
      };

  Map<String, Object?> toJson() => {'kind': kind.name, 'text': text};

  static RoutineStep? fromJson(Object? j) {
    if (j is! Map) return null;
    final kind = StepKind.fromName(j['kind'] as String?);
    if (kind == null) return null;
    final text = (j['text'] as String? ?? '').trim();
    return RoutineStep(kind, text.length > 200 ? text.substring(0, 200) : text);
  }
}

NewsTopic _topic(String name) => NewsTopic.values
    .firstWhere((t) => t.name == name, orElse: () => NewsTopic.india);

@immutable
class Routine {
  const Routine({
    required this.id,
    required this.name,
    required this.steps,
    this.at,
    this.weekdaysOnly = false,
    this.speak = false,
    this.notifyId = 0,
  });

  final String id;
  final String name;
  final List<RoutineStep> steps;

  /// Minutes after midnight for a daily nudge; null for "only when I ask".
  final int? at;
  final bool weekdaysOnly;

  /// Read the routine's words aloud while it runs.
  final bool speak;
  final int notifyId;

  String get whenLabel {
    final a = at;
    if (a == null) return 'When you ask';
    final h = a ~/ 60, m = a % 60;
    final h12 = h % 12 == 0 ? 12 : h % 12;
    final time = '$h12:${m.toString().padLeft(2, '0')} ${h < 12 ? 'AM' : 'PM'}';
    return '${weekdaysOnly ? 'Mon to Fri' : 'Every day'} at $time';
  }

  Routine copyWith({
    String? name,
    List<RoutineStep>? steps,
    int? at,
    bool clearAt = false,
    bool? weekdaysOnly,
    bool? speak,
  }) =>
      Routine(
        id: id,
        name: name ?? this.name,
        steps: steps ?? this.steps,
        at: clearAt ? null : (at ?? this.at),
        weekdaysOnly: weekdaysOnly ?? this.weekdaysOnly,
        speak: speak ?? this.speak,
        notifyId: notifyId,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'steps': [for (final s in steps) s.toJson()],
        'at': at,
        'weekdaysOnly': weekdaysOnly,
        'speak': speak,
        'notifyId': notifyId,
      };

  static Routine? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'] as String?;
    final name = (j['name'] as String? ?? '').trim();
    if (id == null || name.isEmpty) return null;
    final at = j['at'];
    return Routine(
      id: id,
      name: name,
      steps: (j['steps'] as List? ?? const [])
          .map(RoutineStep.fromJson)
          .whereType<RoutineStep>()
          .take(maxSteps)
          .toList(),
      at: at is int && at >= 0 && at < 24 * 60 ? at : null,
      weekdaysOnly: j['weekdaysOnly'] == true,
      speak: j['speak'] == true,
      notifyId: j['notifyId'] is int ? j['notifyId'] as int : 0,
    );
  }
}

const maxSteps = 10;

/// Ready-made routines to start from.
List<(String, List<RoutineStep>, int?)> routineTemplates() => [
      (
        'Morning',
        const [
          RoutineStep(StepKind.say, 'Good morning! Here is your day.'),
          RoutineStep(StepKind.plan),
          RoutineStep(StepKind.habits),
          RoutineStep(StepKind.news, 'india'),
        ],
        7 * 60,
      ),
      (
        'Study session',
        const [
          RoutineStep(StepKind.say, "Phone on silent. Let's focus."),
          RoutineStep(StepKind.focus),
          RoutineStep(StepKind.open, 'study'),
        ],
        null,
      ),
      (
        'Wind down',
        const [
          RoutineStep(StepKind.habits),
          RoutineStep(StepKind.say,
              "Write tomorrow's top 3 tasks, then put the phone away."),
          RoutineStep(StepKind.open, 'planner'),
        ],
        22 * 60,
      ),
    ];

final routinesClockProvider =
    Provider<DateTime Function()>((ref) => DateTime.now);

final routinesProvider =
    NotifierProvider<RoutinesController, List<Routine>>(RoutinesController.new);

/// Routines, kept in app storage, with an optional daily nudge.
class RoutinesController extends Notifier<List<Routine>> {
  static const _key = 'routines.v1';
  int _counter = 0;

  @override
  List<Routine> build() {
    final raw = ref.watch(sharedPreferencesProvider).getString(_key);
    if (raw == null) return const [];
    try {
      return (jsonDecode(raw) as List)
          .map(Routine.fromJson)
          .whereType<Routine>()
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _save() => ref.read(sharedPreferencesProvider).setString(
        _key,
        jsonEncode([for (final r in state) r.toJson()]),
      );

  Routine? byId(String id) => state.where((r) => r.id == id).firstOrNull;

  Future<Routine> add(
    String name,
    List<RoutineStep> steps, {
    int? at,
    bool weekdaysOnly = false,
    bool speak = false,
  }) async {
    final now = ref.read(routinesClockProvider)();
    _counter++;
    final r = Routine(
      id: 'r${now.microsecondsSinceEpoch}$_counter',
      name: name.trim(),
      steps: steps.take(maxSteps).toList(),
      at: at,
      weekdaysOnly: weekdaysOnly,
      speak: speak,
      notifyId: (800000000 +
              (now.millisecondsSinceEpoch ~/ 1000) % 99999999 +
              _counter) &
          0x7fffffff,
    );
    state = [...state, r];
    await _save();
    await _ring(r);
    return r;
  }

  Future<void> save(Routine r) async {
    state = [for (final x in state) x.id == r.id ? r : x];
    await _save();
    await _ring(r);
  }

  Future<void> remove(String id) async {
    final r = byId(id);
    if (r == null) return;
    state = state.where((x) => x.id != id).toList();
    await _save();
    await ref.read(reminderSchedulerProvider).cancel(r.notifyId);
  }

  /// The daily nudge: a notification at the routine's time; tapping it
  /// opens the routine and runs it.
  Future<bool> _ring(Routine r) async {
    final rings = ref.read(reminderSchedulerProvider);
    await rings.cancel(r.notifyId);
    final at = r.at;
    if (at == null) return true;
    final now = ref.read(routinesClockProvider)();
    var next = DateTime(now.year, now.month, now.day, at ~/ 60, at % 60);
    if (!next.isAfter(now)) next = next.add(const Duration(days: 1));
    while (r.weekdaysOnly && next.weekday > DateTime.friday) {
      next = next.add(const Duration(days: 1));
    }
    if (!await rings.requestPermission()) return false;
    return rings.schedule(
      id: r.notifyId,
      title: r.name,
      body: 'Tap to start your ${r.name.toLowerCase()} routine',
      at: next,
      repeat: r.weekdaysOnly ? RepeatRule.weekdays : RepeatRule.daily,
      payload: routinePayload(r.id),
    );
  }
}

String routinePayload(String id) => 'routine:$id';

/// The routine id in a notification payload, or null.
String? routineIdFromPayload(String payload) =>
    payload.startsWith('routine:') ? payload.substring(8) : null;

/// What one step did.
@immutable
class StepResult {
  const StepResult(this.step, this.lines, {this.ok = true, this.route});

  final RoutineStep step;
  final List<String> lines;
  final bool ok;

  /// For "open" steps: where the button goes.
  final String? route;
}

final routineRunnerProvider = Provider<RoutineRunner>(RoutineRunner.new);

class RoutineRunner {
  RoutineRunner(this.ref);

  final Ref ref;

  /// Runs the steps in order, giving each result as soon as it is ready.
  Stream<StepResult> run(Routine routine) async* {
    final safety = ref.read(safetyProvider);
    if (safety.emergencyStop) {
      yield StepResult(
        const RoutineStep(StepKind.say),
        const ['Emergency stop is on, so the routine did not run.'],
        ok: false,
      );
      return;
    }
    for (final step in routine.steps) {
      final result = await _step(step);
      if (routine.speak && result.ok && step.kind != StepKind.open) {
        await _speak(result.lines.join('. '));
      }
      yield result;
    }
  }

  Future<void> _speak(String text) async {
    if (text.trim().isEmpty) return;
    final v = ref.read(voiceSettingsProvider);
    try {
      await ref.read(voiceOutputProvider).speak(
            text,
            localeId: ref.read(voiceLocaleProvider),
            rate: v.rate,
            pitch: v.pitch,
          );
    } catch (_) {
      // Speaking is a nice extra; the text is on screen anyway.
    }
  }

  Future<StepResult> _step(RoutineStep step) async {
    final now = ref.read(routinesClockProvider)();
    switch (step.kind) {
      case StepKind.say:
        return StepResult(step, [step.text.isEmpty ? 'Hello!' : step.text]);
      case StepKind.plan:
        final planner = ref.read(plannerProvider.notifier);
        await planner.ready();
        final today = todayItems(ref.read(plannerProvider), now);
        if (today.isEmpty) {
          return StepResult(step, const ['Nothing is planned for today.']);
        }
        return StepResult(step, [
          '${today.length} for today:',
          for (final i in today.take(6)) '• ${i.title}',
          if (today.length > 6) '…and ${today.length - 6} more in Planner',
        ]);
      case StepKind.habits:
        final goals = ref.read(goalsProvider.notifier);
        await goals.ready();
        final g = ref.read(goalsProvider);
        final left = [
          for (final h in g.habits)
            if (h.on(now) && !g.checked(h.id, now)) h,
        ];
        if (g.habits.isEmpty) {
          return StepResult(step, const ['No habits yet. Add them in Goals.']);
        }
        if (left.isEmpty) {
          return StepResult(step, const ['All of today\'s habits are done.']);
        }
        return StepResult(step, [
          '${left.length} habit${left.length == 1 ? '' : 's'} left today:',
          for (final h in left) '• ${h.name}',
        ]);
      case StepKind.addTask:
        final title = step.text.trim();
        if (title.isEmpty) {
          return StepResult(step, const ['No task name was set.'], ok: false);
        }
        final d = await ref.read(safetyProvider.notifier).check(
              ActionKind.createReminder,
              detail: title,
              ask: (_, __) async => true,
            );
        if (!passed(d)) {
          return StepResult(step, const ['Blocked by Safety settings.'],
              ok: false);
        }
        final planner = ref.read(plannerProvider.notifier);
        await planner.ready();
        await planner.add(planner.draft(
          title,
          due: DateTime(now.year, now.month, now.day),
        ));
        return StepResult(step, ['Added "$title" for today.']);
      case StepKind.focus:
        final timer = ref.read(focusTimerProvider);
        if (timer.running) {
          return StepResult(step, const ['A focus session is already on.']);
        }
        await ref.read(focusTimerProvider.notifier).start();
        return StepResult(step, [
          'Focus timer started: ${ref.read(focusTimerProvider).focusMinutes} '
              'minutes.',
        ]);
      case StepKind.news:
        final topic = _topic(step.text);
        try {
          final items = await ref.read(newsServiceProvider).fetch(topic);
          if (items.isEmpty) {
            return StepResult(step, const ['No headlines right now.']);
          }
          return StepResult(step, [
            '${topic.label} headlines:',
            for (final n in items.take(3)) '• ${n.title}',
          ]);
        } catch (_) {
          return StepResult(step, const ['Could not load the news (offline?).'],
              ok: false);
        }
      case StepKind.open:
        final screen = routineScreens[step.text] ?? routineScreens['planner']!;
        return StepResult(step, ['Open ${screen.$1}'], route: screen.$2);
    }
  }
}

/// "run my morning routine", "morning routine chalao", "start study
/// session" → the routine it names, if any.
Routine? parseRoutineCommand(String text, List<Routine> routines) {
  if (routines.isEmpty) return null;
  final t = text.toLowerCase().trim().replaceAll(RegExp(r'[.!?।]+$'), '');
  final asks = RegExp(
    r'^(run|start|begin|do|play)\b|\b(routine)\b.*\b(chalao|chala do|shuru karo|start karo|karo)$|'
    r'\b(chalao|chala do|shuru karo|start karo)$',
  );
  if (!asks.hasMatch(t)) return null;
  Routine? best;
  for (final r in routines) {
    final n = r.name.toLowerCase();
    if (t.contains(n) && (best == null || n.length > best.name.length)) {
      best = r;
    }
  }
  return best;
}
