import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/ai/ai_types.dart';
import 'package:aurix/core/memory/memory.dart';
import 'package:aurix/core/planner/planner.dart';
import 'package:aurix/core/planner/reminders.dart';
import 'package:aurix/core/safety/safety.dart';
import 'package:aurix/core/security/secret_store.dart';
import 'package:aurix/core/settings/settings_controller.dart';
import 'package:aurix/features/chat/chat_controller.dart';
import 'package:aurix/features/chat/chat_repository.dart';
import 'package:aurix/features/planner/calendar_view.dart';
import 'package:aurix/features/planner/plan_format.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aurix/core/docs/documents.dart';
import 'package:aurix/core/money/money.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_ai.dart';
import '../support/fake_reminders.dart';

// Friday 11 December 2026, 10:00.
final now = DateTime(2026, 12, 11, 10);

Future<(ProviderContainer, FakeReminderScheduler, InMemoryPlannerStore)>
    makeContainer({
  Map<String, Object> prefs = const {},
  bool allowed = true,
  FakeGateway? gateway,
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final p = await SharedPreferences.getInstance();
  final rings = FakeReminderScheduler(allowed: allowed);
  final store = InMemoryPlannerStore();
  final c = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(p),
      secretStoreProvider.overrideWithValue(MemorySecretStore()),
      chatRepositoryProvider.overrideWithValue(MemoryChatRepository()),
      memoryStoreProvider.overrideWithValue(InMemoryMemoryStore()),
      plannerStoreProvider.overrideWithValue(store),
      docStoreProvider.overrideWithValue(InMemoryDocStore()),
      moneyStoreProvider.overrideWithValue(InMemoryMoneyStore()),
      reminderSchedulerProvider.overrideWithValue(rings),
      auditLogProvider.overrideWithValue(MemoryAuditLog()),
      aiGatewayProvider.overrideWithValue(gateway ?? FakeGateway()),
      clockProvider.overrideWithValue(() => now),
      plannerClockProvider.overrideWithValue(() => now),
    ],
  );
  addTearDown(c.dispose);
  c.read(chatProvider);
  await c.read(plannerProvider.notifier).ready();
  return (c, rings, store);
}

void main() {
  test('A timed reminder rings; a plain task does not', () async {
    final (c, rings, store) = await makeContainer();
    final planner = c.read(plannerProvider.notifier);
    final call = planner.draft(
      'Call Ma',
      kind: PlanKind.reminder,
      due: DateTime(2026, 12, 11, 17),
      hasTime: true,
    );
    expect(await planner.add(call), RingResult.scheduled);
    expect(rings.scheduled[call.notifyId]!.title, 'Call Ma');
    expect(rings.permissionAsks, 1);

    final buy = planner.draft('Buy pens');
    expect(await planner.add(buy), RingResult.none);
    expect(store.items, hasLength(2));

    final alarm = planner.draft(
      'Wake up',
      kind: PlanKind.alarm,
      due: DateTime(2026, 12, 12, 6),
      hasTime: true,
    );
    await planner.add(alarm);
    expect(rings.scheduled[alarm.notifyId]!.alarm, isTrue);
    expect(rings.permissionAsks, 1, reason: 'asked only once');
  });

  test('Past times, refused notifications and Safety are reported', () async {
    var (c, _, _) = await makeContainer();
    var planner = c.read(plannerProvider.notifier);
    final past = planner.draft('Old',
        kind: PlanKind.reminder, due: DateTime(2026, 12, 11, 8), hasTime: true);
    expect(await planner.add(past), RingResult.past);

    (c, _, _) = await makeContainer(allowed: false);
    planner = c.read(plannerProvider.notifier);
    final later = planner.draft('Later',
        kind: PlanKind.reminder,
        due: DateTime(2026, 12, 11, 18),
        hasTime: true);
    expect(await planner.add(later), RingResult.notAllowed);

    (c, _, _) = await makeContainer(
      prefs: const {'safety.level.setAlarm': 'blocked'},
    );
    planner = c.read(plannerProvider.notifier);
    final alarm = planner.draft('A',
        kind: PlanKind.alarm, due: DateTime(2026, 12, 12, 6), hasTime: true);
    expect(await planner.add(alarm), RingResult.blocked);
  });

  test('Done, edit and delete cancel or move the ring', () async {
    final (c, rings, store) = await makeContainer();
    final planner = c.read(plannerProvider.notifier);
    final item = planner.draft('Study',
        kind: PlanKind.reminder,
        due: DateTime(2026, 12, 11, 19),
        hasTime: true);
    await planner.add(item);
    await planner.toggleDone(item.id);
    expect(c.read(plannerProvider).single.done, isTrue);
    expect(rings.scheduled, isEmpty);
    await planner.toggleDone(item.id);
    expect(rings.scheduled, hasLength(1));

    await planner.update(
      c.read(plannerProvider).single.copyWith(due: DateTime(2026, 12, 11, 20)),
    );
    expect(rings.scheduled.values.single.at, DateTime(2026, 12, 11, 20));

    await planner.remove(item.id);
    expect(store.items, isEmpty);
    expect(rings.scheduled, isEmpty);
  });

  test('Lists: sorting, today, upcoming, no date, late, calendar', () async {
    final (c, _, _) = await makeContainer();
    final planner = c.read(plannerProvider.notifier);
    await planner.add(planner.draft('Someday'));
    await planner.add(planner.draft('Late', due: DateTime(2026, 12, 9)));
    await planner.add(planner.draft('Tonight',
        due: DateTime(2026, 12, 11, 21), hasTime: true));
    await planner.add(planner.draft('Next week', due: DateTime(2026, 12, 18)));
    await planner.add(planner.draft('Gym',
        kind: PlanKind.reminder,
        due: DateTime(2026, 12, 11, 18),
        hasTime: true,
        repeat: RepeatRule.weekdays));
    final items = c.read(plannerProvider);
    expect(items.map((i) => i.title).first, 'Late');
    expect(todayItems(items, now).map((i) => i.title),
        containsAll(['Late', 'Tonight', 'Gym']));
    expect(upcomingItems(items, now).single.title, 'Next week');
    expect(somedayItems(items).single.title, 'Someday');
    expect(isOverdue(items.first, now), isTrue);

    expect(itemsOn(items, DateTime(2026, 12, 12)), isEmpty, reason: 'Saturday');
    expect(itemsOn(items, DateTime(2026, 12, 14)).single.title, 'Gym');
    expect(itemsOn(items, DateTime(2026, 12, 18)).map((i) => i.title),
        containsAll(['Next week', 'Gym']));

    await planner.toggleDone(items.first.id);
    expect(c.read(plannerProvider).last.title, 'Late');
    expect(await planner.clearDone(), 1);
  });

  test('Text for when it is', () {
    PlanItem at(DateTime? d,
            {bool time = true, RepeatRule r = RepeatRule.none}) =>
        PlanItem(
            id: 'x',
            title: 'X',
            createdAt: now,
            due: d,
            hasTime: time,
            repeat: r);
    expect(whenText(at(DateTime(2026, 12, 11, 17)), now), 'Today, 5:00 PM');
    expect(whenText(at(DateTime(2026, 12, 12), time: false), now), 'Tomorrow');
    expect(whenText(at(DateTime(2026, 12, 14, 8)), now), 'Mon 14 Dec, 8:00 AM');
    expect(
        whenText(at(DateTime(2027, 1, 4), time: false), now), 'Mon 4 Jan 2027');
    expect(whenText(at(DateTime(2026, 12, 14, 8), r: RepeatRule.weekly), now),
        'Every Mon, 8:00 AM');
    expect(whenText(at(null), now), 'No date');
  });

  test('Chat sets reminders and lists the plan without the AI', () async {
    final gateway = FakeGateway();
    final (c, rings, _) = await makeContainer(gateway: gateway);
    final chat = c.read(chatProvider.notifier);
    chat.send('remind me to call Ma at 5 pm');
    await pumpEventQueue();
    expect(gateway.requests, isEmpty);
    expect(c.read(chatProvider).messages.last.text,
        contains('Reminder set: **Call Ma** (Today, 5:00 PM)'));
    expect(rings.scheduled, hasLength(1));

    chat.send('kal subah 6 baje ka alarm lagao');
    await pumpEventQueue();
    expect(c.read(chatProvider).messages.last.text, contains('Alarm set'));

    chat.send('show my tasks');
    expect(c.read(chatProvider).messages.last.text, contains('- Call Ma'));
    chat.send("what's my plan for tomorrow?");
    expect(c.read(chatProvider).messages.last.text, contains('- Alarm'));
    expect(gateway.requests, isEmpty);
  });

  test('An empty "plan for today" goes to the AI for help', () async {
    final gateway = FakeGateway();
    final (c, _, _) = await makeContainer(gateway: gateway);
    c.read(chatProvider.notifier).send('aaj ka plan kya hai?');
    expect(gateway.requests, hasLength(1));
  });

  test('Chat answers about a saved file by its name', () async {
    final gateway = FakeGateway();
    final (c, _, _) = await makeContainer(gateway: gateway);
    await c.read(documentsProvider.notifier).add(
          name: 'Soils.pdf',
          kind: 'pdf',
          text: 'Alluvial soil is found in river plains.',
        );
    c
        .read(chatProvider.notifier)
        .send('Explain alluvial soil from my Soils notes');
    await pumpEventQueue();
    final request = gateway.requests.single;
    expect(request.turns.single.text, contains('<file>'));
    expect(request.system, contains('Soils.pdf'));
    gateway.last
      ..add(const AiStarted(AiEngine.gemini))
      ..add(const AiText('It forms in river plains.'));
    await gateway.last.close();
    await pumpEventQueue();
    expect(c.read(chatProvider).messages.last.text,
        startsWith('From **Soils.pdf**'));

    c.read(chatProvider.notifier).send('What is soil erosion?');
    expect(gateway.requests.last.turns.last.text, 'What is soil erosion?');
  });

  test('Done and Snooze buttons on a reminder', () async {
    final (c, rings, _) = await makeContainer();
    final planner = c.read(plannerProvider.notifier);
    final item = planner.draft('Drink water',
        kind: PlanKind.reminder,
        due: DateTime(2026, 12, 11, 11),
        hasTime: true);
    await planner.add(item);
    expect(rings.scheduled.values.single, isNotNull);

    rings.tap(item.id, 'snooze');
    await pumpEventQueue();
    expect(c.read(plannerProvider).single.due, DateTime(2026, 12, 11, 10, 10));
    expect(rings.scheduled.values.single.at, DateTime(2026, 12, 11, 10, 10));

    rings.tap(item.id, 'done');
    await pumpEventQueue();
    expect(c.read(plannerProvider).single.done, isTrue);
    expect(rings.scheduled, isEmpty);

    final gym = planner.draft('Gym',
        kind: PlanKind.reminder,
        due: DateTime(2026, 12, 11, 18),
        hasTime: true,
        repeat: RepeatRule.daily);
    await planner.add(gym);
    rings.tap(gym.id, 'snooze');
    await pumpEventQueue();
    expect(rings.scheduled, hasLength(2));
    expect(c.read(plannerProvider).firstWhere((i) => i.id == gym.id).due,
        DateTime(2026, 12, 11, 18));
    rings.tap('unknown', 'done');
    await pumpEventQueue();
  });
}
