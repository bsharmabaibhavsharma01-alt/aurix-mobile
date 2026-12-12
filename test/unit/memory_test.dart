import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/ai/persona.dart';
import 'package:aurix/core/ai/prompt_builder.dart';
import 'package:aurix/core/memory/memory.dart';
import 'package:aurix/core/memory/memory_commands.dart';
import 'package:aurix/core/safety/safety.dart';
import 'package:aurix/core/security/secret_store.dart';
import 'package:aurix/core/settings/app_settings.dart';
import 'package:aurix/core/settings/settings_controller.dart';
import 'package:aurix/features/chat/chat_controller.dart';
import 'package:aurix/features/chat/chat_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aurix/core/planner/planner.dart';
import 'package:aurix/core/planner/reminders.dart';
import 'package:aurix/core/docs/documents.dart';
import 'package:aurix/core/money/money.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_ai.dart';
import '../support/fake_reminders.dart';

Future<ProviderContainer> makeContainer({
  Map<String, Object> prefs = const {},
  FakeGateway? gateway,
  MemoryStore? store,
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final p = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(p),
      secretStoreProvider.overrideWithValue(MemorySecretStore()),
      chatRepositoryProvider.overrideWithValue(MemoryChatRepository()),
      memoryStoreProvider.overrideWithValue(store ?? InMemoryMemoryStore()),
      plannerStoreProvider.overrideWithValue(InMemoryPlannerStore()),
      docStoreProvider.overrideWithValue(InMemoryDocStore()),
      moneyStoreProvider.overrideWithValue(InMemoryMoneyStore()),
      reminderSchedulerProvider.overrideWithValue(FakeReminderScheduler()),
      auditLogProvider.overrideWithValue(MemoryAuditLog()),
      aiGatewayProvider.overrideWithValue(gateway ?? FakeGateway()),
      clockProvider.overrideWithValue(() => DateTime(2026, 12, 11, 10)),
    ],
  );
  addTearDown(c.dispose);
  c.read(chatProvider);
  await c.read(memoriesProvider.notifier).ready();
  return c;
}

String lastAnswer(ProviderContainer c) =>
    c.read(chatProvider).messages.last.text;

void main() {
  group('Memory commands', () {
    test('English, Hinglish and Hindi "remember"', () {
      expect(
        (parseMemoryCommand('Remember that my exam is on 4 January')!
                as RememberCommand)
            .fact,
        'my exam is on 4 January',
      );
      expect(
        (parseMemoryCommand('yaad rakho ki mujhe chai pasand hai')!
                as RememberCommand)
            .fact,
        'mujhe chai pasand hai',
      );
      expect(
        (parseMemoryCommand('meri class 10 hai, yaad rakhna')!
                as RememberCommand)
            .fact,
        'meri class 10 hai',
      );
      expect(
        (parseMemoryCommand('याद रखो कि मेरा जन्मदिन 5 मई को है')!
                as RememberCommand)
            .fact,
        'मेरा जन्मदिन 5 मई को है',
      );
    });

    test('"forget" and "what do you remember"', () {
      expect(
        (parseMemoryCommand('forget my old address')! as ForgetCommand).what,
        'my old address',
      );
      expect(
        (parseMemoryCommand('chai wali baat bhool jao')! as ForgetCommand).what,
        'chai wali baat',
      );
      expect(
        parseMemoryCommand('What do you remember about me?'),
        isA<ListMemoriesCommand>(),
      );
      expect(parseMemoryCommand('kya yaad hai?'), isA<ListMemoriesCommand>());
      expect(parseMemoryCommand('How do I remember formulas?'), isNull);
      expect(parseMemoryCommand('Explain GST'), isNull);
    });

    test('Facts worth remembering are noticed, questions are not', () {
      expect(
        suggestMemory('Hi. My exam is on 4 January. Help me plan.'),
        'My exam is on 4 January.',
      );
      expect(suggestMemory('mera naam Baibhav hai'), 'mera naam Baibhav hai');
      expect(suggestMemory('What is my exam date?'), isNull);
      expect(suggestMemory('Explain photosynthesis'), isNull);
    });

    test('Clean text, duplicates and matching', () async {
      expect(cleanMemory('  likes   tea. '), 'Likes tea');
      final c = await makeContainer();
      final m = c.read(memoriesProvider.notifier);
      expect(await m.add('Likes tea'), isNotNull);
      expect(await m.add('likes tea.'), isNull);
      await m.add('Exam on 4 January');
      expect(m.find('tea').single.text, 'Likes tea');
      expect(m.find('cricket'), isEmpty);
      final id = m.find('exam').single.id;
      await m.edit(id, 'Exam on 5 January');
      expect(c.read(memoriesProvider).first.text, 'Exam on 5 January');
      await m.remove(id);
      expect(c.read(memoriesProvider).length, 1);
      await m.clear();
      expect(c.read(memoriesProvider), isEmpty);
    });

    test('Saved memories load at start and the oldest go when full', () async {
      final store = InMemoryMemoryStore([
        MemoryItem(id: 'a', text: 'Old fact', createdAt: DateTime(2026)),
      ]);
      final c = await makeContainer(store: store);
      expect(c.read(memoriesProvider).single.text, 'Old fact');
      final m = c.read(memoriesProvider.notifier);
      for (var i = 0; i < maxMemories; i++) {
        await m.add('Fact number $i');
      }
      expect(c.read(memoriesProvider).length, maxMemories);
      expect(store.items.any((i) => i.text == 'Old fact'), isFalse);
    });
  });

  group('Memory in chat', () {
    test('"Remember" saves without asking the AI', () async {
      final gateway = FakeGateway();
      final c = await makeContainer(gateway: gateway);
      c.read(chatProvider.notifier).send('remember that I wake up at 6');
      expect(gateway.requests, isEmpty);
      expect(lastAnswer(c), contains('I wake up at 6'));
      await pumpEventQueue();
      expect(c.read(memoriesProvider).single.text, 'I wake up at 6');
    });

    test('Memories go into the instructions for the AI', () async {
      final c = await makeContainer();
      await c.read(memoriesProvider.notifier).add('Studies in class 10');
      expect(
        c.read(chatProvider.notifier).systemPrompt(),
        contains('- Studies in class 10'),
      );
      await c.read(memoryEnabledProvider.notifier).set(false);
      expect(
        c.read(chatProvider.notifier).systemPrompt(),
        isNot(contains('class 10')),
      );
    });

    test('Prompt builder adds the memory block only when there are some', () {
      final base = buildSystemPrompt(
        settings: const AppSettings(),
        persona: const Persona(),
        now: DateTime(2026, 12, 11),
      );
      expect(base, isNot(contains('asked you to remember')));
    });

    test('With "ask first", remembering waits for a tap', () async {
      final c = await makeContainer(
        prefs: const {'safety.level.rememberFacts': 'askFirst'},
      );
      c.read(chatProvider.notifier).send('remember that I like cricket');
      expect(c.read(memoriesProvider), isEmpty);
      final offer = c.read(memoryOfferProvider)!;
      expect(offer.kind, MemoryOfferKind.save);
      expect(offer.text, 'I like cricket');
    });

    test('Blocked or off: nothing is saved, and AURIX says why', () async {
      final c = await makeContainer(
        prefs: const {'safety.level.rememberFacts': 'blocked'},
      );
      c.read(chatProvider.notifier).send('remember that I like cricket');
      expect(lastAnswer(c), contains('blocked'));
      await c.read(memoryEnabledProvider.notifier).set(false);
      c.read(chatProvider.notifier).send('remember that I like tea');
      expect(lastAnswer(c), contains('Memory is off'));
      expect(c.read(memoriesProvider), isEmpty);
    });

    test('Forget offers the matching memory; list shows them all', () async {
      final c = await makeContainer();
      final m = c.read(memoriesProvider.notifier);
      await m.add('Likes cricket');
      await m.add('Exam on 4 January');
      final chat = c.read(chatProvider.notifier);
      chat.send('forget cricket');
      expect(c.read(memoryOfferProvider)!.items.single.text, 'Likes cricket');
      chat.send('forget my pet');
      expect(lastAnswer(c), contains('could not find'));
      chat.send('what do you remember?');
      expect(lastAnswer(c), contains('- Likes cricket'));
      expect(lastAnswer(c), contains('- Exam on 4 January'));
    });

    test('A stated fact is offered while AURIX answers normally', () async {
      final gateway = FakeGateway();
      final c = await makeContainer(gateway: gateway);
      c.read(chatProvider.notifier).send('My exam is on 4 January. Plan it.');
      expect(gateway.requests, hasLength(1));
      final offer = c.read(memoryOfferProvider)!;
      expect(offer.text, 'My exam is on 4 January');
      expect(offer.source, MemorySource.suggested);
    });

    test('Hinglish replies follow the app language', () async {
      final c =
          await makeContainer(prefs: const {'settings.language': 'hinglish'});
      c.read(chatProvider.notifier).send('kya yaad hai?');
      expect(lastAnswer(c), contains('kuch yaad nahi'));
    });
  });
}
