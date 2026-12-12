import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/ai/ai_types.dart';
import 'package:aurix/core/db/app_database.dart';
import 'package:aurix/core/security/secret_store.dart';
import 'package:aurix/core/settings/settings_controller.dart';
import 'package:aurix/features/chat/chat_controller.dart';
import 'package:aurix/features/chat/chat_message.dart';
import 'package:aurix/features/chat/chat_repository.dart';
import 'package:aurix/features/chat/conversations_screen.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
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

ChatMessage _msg(
  String id,
  ChatAuthor author,
  String text,
  DateTime at, {
  MessageState state = MessageState.done,
  AiEngine? engine,
  String? error,
  AiErrorKind? kind,
}) =>
    ChatMessage(
      id: id,
      author: author,
      text: text,
      createdAt: at,
      state: state,
      engine: engine,
      error: error,
      errorKind: kind,
    );

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('Chat titles come from the first line, shortened', () {
    expect(titleFrom('  Explain GST\nin detail'), 'Explain GST');
    final long = titleFrom(
      'Please make me a very detailed study plan for all my preboard exams',
    );
    expect(long.length, lessThanOrEqualTo(49));
    expect(long, endsWith('…'));
  });

  test('History dates read naturally', () {
    final now = DateTime(2026, 12, 11, 20);
    expect(whenLabel(DateTime(2026, 12, 11, 9, 5), now), '9:05 AM');
    expect(whenLabel(DateTime(2026, 12, 10, 23), now), 'Yesterday');
    expect(whenLabel(DateTime(2026, 11, 2), now), '2 Nov');
    expect(whenLabel(DateTime(2025, 11, 2), now), '2 Nov 2025');
  });

  group('Database', () {
    late AppDatabase db;
    late DriftChatRepository repo;
    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = DriftChatRepository(db);
    });
    tearDown(() => db.close());

    test('Messages are saved and read back exactly', () async {
      final t = DateTime(2026, 12, 11, 10);
      await repo.createConversation('c1', 'GST', t);
      await repo.saveMessage(
          'c1', _msg('m1', ChatAuthor.user, 'Explain GST', t));
      await repo.saveMessage(
        'c1',
        _msg(
          'm2',
          ChatAuthor.aurix,
          'GST is a tax…',
          t.add(const Duration(seconds: 5)),
          engine: AiEngine.groq,
        ),
      );
      await repo.saveMessage(
        'c1',
        _msg(
          'm3',
          ChatAuthor.aurix,
          '',
          t.add(const Duration(seconds: 9)),
          state: MessageState.failed,
          error: 'No internet connection.',
          kind: AiErrorKind.network,
        ),
      );
      final back = await repo.messages('c1');
      expect(back.map((m) => m.id), ['m1', 'm2', 'm3']);
      expect(back[0].isUser, isTrue);
      expect(back[1].engine, AiEngine.groq);
      expect(back[2].state, MessageState.failed);
      expect(back[2].errorKind, AiErrorKind.network);
      expect(back[1].createdAt, t.add(const Duration(seconds: 5)));
    });

    test('The list is pinned first, then newest, with a preview', () async {
      final t = DateTime(2026, 12, 11, 10);
      await repo.createConversation('old', 'Old chat', t);
      await repo.createConversation(
          'new', 'New chat', t.add(const Duration(hours: 1)));
      await repo.saveMessage(
        'old',
        _msg('a', ChatAuthor.aurix, '**Bold** answer here',
            t.add(const Duration(minutes: 1))),
      );
      var list = await repo.watchConversations().first;
      expect(list.map((c) => c.id), ['new', 'old']);
      expect(list.last.preview, 'Bold answer here');
      expect(list.last.messageCount, 1);

      await repo.setPinned('old', true);
      list = await repo.watchConversations().first;
      expect(list.first.id, 'old');
      expect(list.first.pinned, isTrue);
    });

    test('Search finds titles and message text; % is literal', () async {
      final t = DateTime(2026, 12, 11);
      await repo.createConversation('a', 'Study plan', t);
      await repo.createConversation('b', 'Shopping', t);
      await repo.saveMessage(
          'b', _msg('x', ChatAuthor.user, 'buy 50% off shoes', t));
      expect((await repo.search('study')).map((c) => c.id), ['a']);
      expect((await repo.search('SHOES')).map((c) => c.id), ['b']);
      expect((await repo.search('50%')).map((c) => c.id), ['b']);
      expect(await repo.search('%'), hasLength(1));
      expect(await repo.search('nothing like this'), isEmpty);
    });

    test('Rename, delete one message, delete a chat, delete all', () async {
      final t = DateTime(2026, 12, 11);
      await repo.createConversation('a', 'A', t);
      await repo.createConversation('b', 'B', t);
      await repo.saveMessage('a', _msg('1', ChatAuthor.user, 'hi', t));
      await repo.saveMessage('a', _msg('2', ChatAuthor.aurix, 'hello', t));
      await repo.rename('a', 'Greetings');
      await repo.deleteMessage('2');
      expect((await repo.messages('a')).map((m) => m.id), ['1']);
      expect(
          (await repo.watchConversations().first)
              .firstWhere((c) => c.id == 'a')
              .title,
          'Greetings');
      await repo.deleteConversation('a');
      expect(await repo.messages('a'), isEmpty);
      expect((await repo.watchConversations().first).map((c) => c.id), ['b']);
      await repo.deleteAll();
      expect(await repo.watchConversations().first, isEmpty);
    });
  });

  group('Chat controller saves to history', () {
    late AppDatabase db;
    late DriftChatRepository repo;
    late FakeGateway gateway;
    late ProviderContainer c;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      repo = DriftChatRepository(db);
      gateway = FakeGateway();
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secretStoreProvider.overrideWithValue(MemorySecretStore()),
          chatRepositoryProvider.overrideWithValue(repo),
          memoryStoreProvider.overrideWithValue(DriftMemoryStore(db)),
          plannerStoreProvider.overrideWithValue(InMemoryPlannerStore()),
          docStoreProvider.overrideWithValue(InMemoryDocStore()),
          moneyStoreProvider.overrideWithValue(InMemoryMoneyStore()),
          reminderSchedulerProvider.overrideWithValue(FakeReminderScheduler()),
          aiGatewayProvider.overrideWithValue(gateway),
        ],
      );
    });
    tearDown(() async {
      c.dispose();
      await db.close();
    });

    Future<void> answer(String text) async {
      gateway.last
        ..add(const AiStarted(AiEngine.gemini))
        ..add(AiText(text));
      await gateway.last.close();
      await Future<void>.delayed(Duration.zero);
    }

    test('A conversation is created with a title and both messages', () async {
      final chat = c.read(chatProvider.notifier)..send('Explain GST simply');
      await answer('GST is one tax for goods and services.');
      await chat.flush();

      final list = await repo.watchConversations().first;
      expect(list.single.title, 'Explain GST simply');
      final saved = await repo.messages(list.single.id);
      expect(saved.map((m) => m.text),
          ['Explain GST simply', 'GST is one tax for goods and services.']);
      expect(saved.last.engine, AiEngine.gemini);
    });

    test('A saved chat opens again; new chat keeps it in history', () async {
      final chat = c.read(chatProvider.notifier)..send('First question');
      await answer('First answer');
      await chat.flush();
      final id = c.read(chatProvider).conversationId!;

      chat.newChat();
      expect(c.read(chatProvider).isEmpty, isTrue);
      chat.send('Second chat');
      await answer('Second answer');
      await chat.flush();
      expect(await repo.watchConversations().first, hasLength(2));

      await chat.open(id);
      expect(c.read(chatProvider).conversationId, id);
      expect(c.read(chatProvider).messages.map((m) => m.text),
          ['First question', 'First answer']);

      // Continuing the old chat sends its history to the AI.
      chat.send('Follow up');
      expect(gateway.requests.last.turns.map((t) => t.text),
          ['First question', 'First answer', 'Follow up']);
    });

    test('Retry replaces the saved answer; stop saves what was written',
        () async {
      final chat = c.read(chatProvider.notifier)..send('Tell a story');
      gateway.last.add(const AiText('Once upon'));
      await Future<void>.delayed(Duration.zero);
      chat.stop();
      await chat.flush();
      final id = c.read(chatProvider).conversationId!;
      var saved = await repo.messages(id);
      expect(saved.last.state, MessageState.stopped);
      expect(saved.last.text, 'Once upon');

      chat.retry();
      await answer('A new story');
      await chat.flush();
      saved = await repo.messages(id);
      expect(saved.map((m) => m.text), ['Tell a story', 'A new story']);
    });
  });
}
