import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/ai/ai_types.dart';
import 'package:aurix/core/security/secret_store.dart';
import 'package:aurix/core/settings/settings_controller.dart';
import 'package:aurix/features/chat/chat_controller.dart';
import 'package:aurix/features/chat/chat_message.dart';
import 'package:aurix/features/chat/chat_repository.dart';
import 'package:aurix/features/chat/widgets/markdown_lite.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aurix/core/memory/memory.dart';
import 'package:aurix/core/planner/planner.dart';
import 'package:aurix/core/planner/reminders.dart';
import 'package:aurix/core/docs/documents.dart';
import 'package:aurix/core/money/money.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_ai.dart';
import '../support/fake_reminders.dart';

Future<ProviderContainer> _container(
  FakeGateway gateway, {
  ChatRepository? repo,
}) async {
  SharedPreferences.setMockInitialValues({'settings.name': 'Baibhav Sharma'});
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      secretStoreProvider.overrideWithValue(MemorySecretStore()),
      chatRepositoryProvider.overrideWithValue(repo ?? MemoryChatRepository()),
      memoryStoreProvider.overrideWithValue(InMemoryMemoryStore()),
      plannerStoreProvider.overrideWithValue(InMemoryPlannerStore()),
      docStoreProvider.overrideWithValue(InMemoryDocStore()),
      moneyStoreProvider.overrideWithValue(InMemoryMoneyStore()),
      reminderSchedulerProvider.overrideWithValue(FakeReminderScheduler()),
      aiGatewayProvider.overrideWithValue(gateway),
      clockProvider.overrideWithValue(() => DateTime(2026, 12, 11, 10)),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

Future<void> _flush() => Future<void>.delayed(Duration.zero);

void main() {
  group('Markdown', () {
    test('Headings, lists, quotes and code become blocks', () {
      final blocks = parseBlocks(
        '# Plan\nIntro line\nsecond line\n\n- one\n* two\n1. first\n'
        '> wise words\n```\nprint(1)\n```\nend',
      );
      expect(blocks.map((b) => b.kind).toList(), [
        BlockKind.heading,
        BlockKind.paragraph,
        BlockKind.item,
        BlockKind.item,
        BlockKind.item,
        BlockKind.quote,
        BlockKind.code,
        BlockKind.paragraph,
      ]);
      expect(blocks[1].text, 'Intro line\nsecond line');
      expect(blocks[4].marker, '1.');
      expect(blocks[6].text, 'print(1)');
    });

    test('A half-written code block still renders', () {
      final blocks = parseBlocks('Look:\n```\nfor i in x:');
      expect(blocks.last.kind, BlockKind.code);
      expect(blocks.last.text, 'for i in x:');
    });

    test('Bold, italic and code inside a line', () {
      final spans = inlineSpans(
        'A **bold** and *soft* and `x = 1` end',
        const TextStyle(fontSize: 15),
      ).cast<TextSpan>();
      expect(spans.map((s) => s.text).toList(),
          ['A ', 'bold', ' and ', 'soft', ' and ', 'x = 1', ' end']);
      expect(spans[1].style!.fontWeight, FontWeight.w700);
      expect(spans[3].style!.fontStyle, FontStyle.italic);
    });

    test('Lone asterisks stay as text', () {
      final spans = inlineSpans('5 * 3 = 15', const TextStyle());
      expect((spans.single as TextSpan).text, '5 * 3 = 15');
    });
  });

  group('Chat controller', () {
    test('Send streams an answer and records the engine', () async {
      final gateway = FakeGateway();
      final c = await _container(gateway);
      final chat = c.read(chatProvider.notifier);

      chat.send('  Hello AURIX  ');
      var state = c.read(chatProvider);
      expect(state.messages.first.text, 'Hello AURIX');
      expect(state.isReplying, isTrue);
      expect(gateway.requests.single.turns.single.text, 'Hello AURIX');
      expect(gateway.requests.single.system, contains('Baibhav'));

      gateway.last
        ..add(const AiStarted(AiEngine.gemini))
        ..add(const AiText('Namaste '))
        ..add(const AiText('Baibhav!'));
      await _flush();
      expect(c.read(chatProvider).messages.last.text, 'Namaste Baibhav!');

      await gateway.last.close();
      await _flush();
      state = c.read(chatProvider);
      expect(state.isReplying, isFalse);
      expect(state.messages.last.state, MessageState.done);
      expect(state.messages.last.engine, AiEngine.gemini);
    });

    test('Nothing is sent while an answer is still coming', () async {
      final gateway = FakeGateway();
      final c = await _container(gateway);
      final chat = c.read(chatProvider.notifier);
      chat.send('one');
      chat.send('two');
      expect(gateway.requests, hasLength(1));
      chat.send('   ');
      expect(c.read(chatProvider).messages, hasLength(2));
    });

    test('Stop keeps the text so far', () async {
      final gateway = FakeGateway();
      final c = await _container(gateway);
      final chat = c.read(chatProvider.notifier)..send('Tell me a story');
      gateway.last.add(const AiText('Once upon a time '));
      await _flush();
      chat.stop();
      final last = c.read(chatProvider).messages.last;
      expect(last.state, MessageState.stopped);
      expect(last.text, 'Once upon a time');
      expect(c.read(chatProvider).isReplying, isFalse);
    });

    test('An error shows its message, and retry asks again', () async {
      final gateway = FakeGateway();
      final c = await _container(gateway);
      final chat = c.read(chatProvider.notifier)..send('Hi');
      gateway.last.addError(
        const AiException(AiErrorKind.network, 'No internet connection.'),
      );
      await _flush();
      final failed = c.read(chatProvider).messages.last;
      expect(failed.state, MessageState.failed);
      expect(failed.error, 'No internet connection.');

      chat.retry();
      expect(gateway.requests, hasLength(2));
      // The failed answer is not sent back to the AI.
      expect(gateway.requests.last.turns, hasLength(1));
      expect(c.read(chatProvider).messages, hasLength(2));
    });

    test('Only the latest messages go to the AI', () async {
      final gateway = FakeGateway();
      final c = await _container(gateway);
      final chat = c.read(chatProvider.notifier);
      for (var i = 0; i < 15; i++) {
        chat.send('q$i');
        gateway.last.add(AiText('a$i'));
        await gateway.last.close();
        await _flush();
      }
      expect(gateway.requests.last.turns, hasLength(historyLimit));
      expect(gateway.requests.last.turns.last.text, 'q14');
    });

    test('Clear starts a fresh chat; delete removes one message', () async {
      final gateway = FakeGateway();
      final c = await _container(gateway);
      final chat = c.read(chatProvider.notifier)..send('Hi');
      gateway.last.add(const AiText('Hello'));
      await gateway.last.close();
      await _flush();
      final first = c.read(chatProvider).messages.first;
      chat.delete(first.id);
      expect(c.read(chatProvider).messages, hasLength(1));
      chat.newChat();
      expect(c.read(chatProvider).isEmpty, isTrue);
    });

    test('Long messages are cut to the limit', () async {
      final gateway = FakeGateway();
      final c = await _container(gateway);
      c.read(chatProvider.notifier).send('x' * (maxMessageLength + 50));
      expect(c.read(chatProvider).messages.first.text.length, maxMessageLength);
    });
  });

  test('The demo gateway streams an answer that quotes the question', () async {
    const gateway = DemoGateway(wordDelay: Duration.zero);
    final events = await gateway
        .reply(const AiRequest(system: '', turns: [AiTurn(AiRole.user, 'Hi')]))
        .toList();
    expect(events.first, isA<AiStarted>());
    final text = events.whereType<AiText>().map((e) => e.delta).join();
    expect(text, contains('"Hi"'));
  });
}
