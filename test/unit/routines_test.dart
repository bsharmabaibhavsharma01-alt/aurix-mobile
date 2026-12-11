import 'dart:convert';

import 'package:aurix/core/goals/goals.dart';
import 'package:aurix/core/planner/planner.dart';
import 'package:aurix/core/planner/reminders.dart';
import 'package:aurix/core/research/news.dart';
import 'package:aurix/core/routines/routines.dart';
import 'package:aurix/core/safety/safety.dart';
import 'package:aurix/core/settings/settings_controller.dart';
import 'package:aurix/core/study/focus_timer.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../support/app_harness.dart';
import '../support/fake_reminders.dart';
import '../support/fake_voice.dart';

// Friday 11 December 2026, 8 PM.
final now = DateTime(2026, 12, 11, 20);

const _rss = '<rss><channel>'
    '<item><title>Rain in Delhi - NDTV</title>'
    '<link>https://news.google.com/a</link></item>'
    '<item><title>New metro line - The Hindu</title>'
    '<link>https://news.google.com/b</link></item>'
    '</channel></rss>';

void main() {
  late FakeReminderScheduler rings;
  late FakeVoiceOutput speaker;

  Future<ProviderContainer> make({
    Map<String, Object> prefs = onboardedPrefs,
    bool newsWorks = true,
  }) async {
    rings = FakeReminderScheduler();
    speaker = FakeVoiceOutput();
    final overrides = await testOverrides(
      prefs: prefs,
      reminders: rings,
      speaker: speaker,
      extra: [
        routinesClockProvider.overrideWithValue(() => now),
        plannerClockProvider.overrideWithValue(() => now),
        goalsClockProvider.overrideWithValue(() => now),
        newsServiceProvider.overrideWithValue(NewsService(MockClient(
          (_) async => newsWorks
              ? http.Response.bytes(utf8.encode(_rss), 200)
              : http.Response('down', 503),
        ))),
      ],
    );
    final c = ProviderContainer(overrides: overrides);
    addTearDown(c.dispose);
    return c;
  }

  test('Routines save as JSON and bad data is skipped', () {
    final r = Routine(
      id: 'r1',
      name: 'Morning',
      steps: const [
        RoutineStep(StepKind.say, 'Hi'),
        RoutineStep(StepKind.news, 'sports'),
      ],
      at: 7 * 60 + 30,
      weekdaysOnly: true,
      speak: true,
      notifyId: 5,
    );
    final back = Routine.fromJson(jsonDecode(jsonEncode(r.toJson())))!;
    expect(back.name, 'Morning');
    expect(back.steps.map((s) => s.summary), ['Say: "Hi"', 'Headlines: Sports']);
    expect(back.whenLabel, 'Mon to Fri at 7:30 AM');
    expect(back.speak, isTrue);
    expect(Routine.fromJson({'id': 'x', 'name': ''}), isNull);
    expect(Routine.fromJson('nope'), isNull);
    final odd = Routine.fromJson({
      'id': 'x',
      'name': 'Odd',
      'at': 99999,
      'steps': [
        {'kind': 'pay', 'text': 'x'},
        {'kind': 'open', 'text': 'planner'},
      ],
    })!;
    expect(odd.at, isNull, reason: 'out-of-range time dropped');
    expect(odd.steps.single.kind, StepKind.open, reason: 'unknown kind dropped');
    expect(odd.whenLabel, 'When you ask');
    expect(const RoutineStep(StepKind.open, 'goals').summary,
        'Open Goals and habits');
    expect(
        Routine(id: 'n', name: 'Night', steps: const [], at: 22 * 60 + 5)
            .whenLabel,
        'Every day at 10:05 PM');
  });

  test('Chat commands find the routine by name', () {
    final rs = [
      const Routine(id: 'a', name: 'Morning', steps: []),
      const Routine(id: 'b', name: 'Study session', steps: []),
      const Routine(id: 'c', name: 'Morning walk', steps: []),
    ];
    expect(parseRoutineCommand('run my morning routine', rs)?.id, 'a');
    expect(parseRoutineCommand('Start study session.', rs)?.id, 'b');
    expect(parseRoutineCommand('morning walk routine chalao', rs)?.id, 'c',
        reason: 'the longest matching name wins');
    expect(parseRoutineCommand('study session shuru karo', rs)?.id, 'b');
    expect(parseRoutineCommand('what is a morning routine?', rs), isNull);
    expect(parseRoutineCommand('run the dishwasher', rs), isNull);
    expect(parseRoutineCommand('run morning', const []), isNull);
  });

  test('A routine with a time gets a daily or weekday notification',
      () async {
    final c = await make();
    final ctrl = c.read(routinesProvider.notifier);
    final r = await ctrl.add('Morning', const [RoutineStep(StepKind.plan)],
        at: 7 * 60, weekdaysOnly: true);
    final ring = rings.scheduled[r.notifyId]!;
    // Friday 8 PM → next weekday 7 AM is Monday the 14th.
    expect(ring.at, DateTime(2026, 12, 14, 7));
    expect(ring.repeat, RepeatRule.weekdays);

    await ctrl.save(r.copyWith(weekdaysOnly: false, at: 21 * 60));
    expect(rings.scheduled[r.notifyId]!.at, DateTime(2026, 12, 11, 21));
    expect(rings.scheduled[r.notifyId]!.repeat, RepeatRule.daily);

    await ctrl.save(c.read(routinesProvider).single.copyWith(clearAt: true));
    expect(rings.cancelled, contains(r.notifyId));

    // Kept in app storage.
    expect(c.read(sharedPreferencesProvider).getString('routines.v1'),
        contains('Morning'));

    await ctrl.remove(r.id);
    expect(c.read(routinesProvider), isEmpty);
    await ctrl.remove('missing');
  });

  test('Payloads link a notification to its routine', () {
    expect(routineIdFromPayload(routinePayload('r9')), 'r9');
    expect(routineIdFromPayload('plan-item-1'), isNull);
  });

  test('Running: say, plan, habits, task, focus, news and open', () async {
    final c = await make();
    final planner = c.read(plannerProvider.notifier);
    await planner.add(planner.draft('Revise physics', due: now));
    final goals = c.read(goalsProvider.notifier);
    final h1 = await goals.addHabit('Read 20 pages');
    await goals.addHabit('Walk');
    await goals.toggle(h1.id, now);
    final r = await c.read(routinesProvider.notifier).add(
      'Evening',
      const [
        RoutineStep(StepKind.say, 'Hello Baibhav'),
        RoutineStep(StepKind.plan),
        RoutineStep(StepKind.habits),
        RoutineStep(StepKind.addTask, 'Pack school bag'),
        RoutineStep(StepKind.focus),
        RoutineStep(StepKind.news, 'india'),
        RoutineStep(StepKind.open, 'study'),
      ],
      speak: true,
    );
    final results = await c.read(routineRunnerProvider).run(r).toList();
    expect(results.map((x) => x.ok), everyElement(isTrue));
    expect(results[0].lines, ['Hello Baibhav']);
    expect(results[1].lines.join('\n'), contains('Revise physics'));
    expect(results[2].lines.join('\n'), contains('Walk'));
    expect(results[2].lines.join('\n'), isNot(contains('Read 20 pages')));
    expect(results[3].lines.single, 'Added "Pack school bag" for today.');
    expect(c.read(plannerProvider).map((p) => p.title),
        contains('Pack school bag'));
    expect(results[4].lines.single, contains('25 minutes'));
    expect(c.read(focusTimerProvider).running, isTrue);
    expect(results[5].lines.join('\n'), contains('Rain in Delhi'));
    expect(results[6].route, '/study');
    expect(speaker.spoken, isNotEmpty, reason: 'read aloud is on');
    expect(speaker.spoken.map((s) => s.$1).join(' '),
        isNot(contains('Open Study')));

    // Running again: focus already on.
    final again = await c.read(routineRunnerProvider).run(r).toList();
    expect(again[4].lines.single, contains('already on'));
  });

  test('Empty lists, offline news and blocked steps say so', () async {
    final c = await make(newsWorks: false);
    final r = Routine(id: 'x', name: 'X', steps: const [
      RoutineStep(StepKind.plan),
      RoutineStep(StepKind.habits),
      RoutineStep(StepKind.news, 'world'),
      RoutineStep(StepKind.addTask, ''),
      RoutineStep(StepKind.say),
    ]);
    final res = await c.read(routineRunnerProvider).run(r).toList();
    expect(res[0].lines.single, 'Nothing is planned for today.');
    expect(res[1].lines.single, contains('No habits yet'));
    expect(res[2].ok, isFalse);
    expect(res[3].ok, isFalse);
    expect(res[4].lines.single, 'Hello!');

    await c.read(goalsProvider.notifier).addHabit('Gym', days: weekdaysOnly);
    final g = c.read(goalsProvider).habits.single;
    await c.read(goalsProvider.notifier).toggle(g.id, now);
    final done = await c
        .read(routineRunnerProvider)
        .run(const Routine(id: 'y', name: 'Y', steps: [
          RoutineStep(StepKind.habits),
        ]))
        .toList();
    expect(done.single.lines.single, contains('All of today'));

    await c.read(safetyProvider.notifier).setLevel(
        ActionKind.createReminder, SafetyLevel.blocked);
    final blocked = await c
        .read(routineRunnerProvider)
        .run(const Routine(id: 'z', name: 'Z', steps: [
          RoutineStep(StepKind.addTask, 'Something'),
        ]))
        .toList();
    expect(blocked.single.ok, isFalse);

    await c.read(safetyProvider.notifier).setEmergencyStop(true);
    final stopped = await c
        .read(routineRunnerProvider)
        .run(const Routine(id: 'z', name: 'Z', steps: [
          RoutineStep(StepKind.say, 'hi'),
        ]))
        .toList();
    expect(stopped.single.lines.single, contains('Emergency stop'));
  });

  test('Templates are ready to use', () {
    final t = routineTemplates();
    expect(t.map((x) => x.$1), ['Morning', 'Study session', 'Wind down']);
    expect(t.first.$3, 7 * 60);
    for (final x in t) {
      expect(x.$2.length, lessThanOrEqualTo(maxSteps));
    }
  });
}
