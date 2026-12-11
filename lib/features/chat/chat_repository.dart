import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ai/ai_types.dart';
import '../../core/db/app_database.dart';
import '../../core/db/encrypted_database.dart';
import '../../core/security/secret_store.dart';
import 'chat_message.dart';

/// A conversation as shown in the chat history list.
@immutable
class ConversationSummary {
  const ConversationSummary({
    required this.id,
    required this.title,
    required this.updatedAt,
    this.pinned = false,
    this.preview = '',
    this.messageCount = 0,
  });

  final String id;
  final String title;
  final DateTime updatedAt;
  final bool pinned;

  /// Start of the last message.
  final String preview;
  final int messageCount;
}

/// Where chats are kept. The app uses the encrypted database; tests use
/// [MemoryChatRepository].
abstract interface class ChatRepository {
  Stream<List<ConversationSummary>> watchConversations();
  Future<List<ConversationSummary>> search(String query);
  Future<List<ChatMessage>> messages(String conversationId);
  Future<void> createConversation(String id, String title, DateTime at);
  Future<void> saveMessage(String conversationId, ChatMessage message);
  Future<void> deleteMessage(String messageId);
  Future<void> rename(String conversationId, String title);
  Future<void> setPinned(String conversationId, bool pinned);
  Future<void> deleteConversation(String conversationId);
  Future<void> deleteAll();
}

/// Title for a new chat: the first line of the first question, shortened.
String titleFrom(String text) {
  final line = text.trim().split('\n').first.trim();
  if (line.length <= 48) return line;
  final cut = line.substring(0, 48);
  final space = cut.lastIndexOf(' ');
  return '${space > 24 ? cut.substring(0, space) : cut}…';
}

String _preview(String text) {
  final flat = text
      .replaceAll(RegExp(r'[#*`>_]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return flat.length <= 80 ? flat : '${flat.substring(0, 80)}…';
}

class DriftChatRepository implements ChatRepository {
  DriftChatRepository(this.db);

  final AppDatabase db;

  static const _summarySql = '''
SELECT c.id, c.title, c.updated_at, c.pinned,
  (SELECT m.body FROM messages m WHERE m.conversation_id = c.id
     ORDER BY m.created_at DESC LIMIT 1) AS last_body,
  (SELECT COUNT(*) FROM messages m WHERE m.conversation_id = c.id) AS n
FROM conversations c''';

  ConversationSummary _summary(QueryRow row) => ConversationSummary(
        id: row.read<String>('id'),
        title: row.read<String>('title'),
        updatedAt: row.read<DateTime>('updated_at'),
        pinned: row.read<bool>('pinned'),
        preview: _preview(row.readNullable<String>('last_body') ?? ''),
        messageCount: row.read<int>('n'),
      );

  @override
  Stream<List<ConversationSummary>> watchConversations() => db
      .customSelect(
        '$_summarySql ORDER BY c.pinned DESC, c.updated_at DESC',
        readsFrom: {db.conversations, db.messages},
      )
      .watch()
      .map((rows) => rows.map(_summary).toList());

  @override
  Future<List<ConversationSummary>> search(String query) async {
    final q = query.trim();
    if (q.isEmpty) return watchConversations().first;
    final like =
        '%${q.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_')}%';
    final rows = await db.customSelect(
      '$_summarySql WHERE c.title LIKE ?1 ESCAPE \'\\\' OR EXISTS ('
      'SELECT 1 FROM messages m WHERE m.conversation_id = c.id '
      'AND m.body LIKE ?1 ESCAPE \'\\\') '
      'ORDER BY c.pinned DESC, c.updated_at DESC',
      variables: [Variable.withString(like)],
      readsFrom: {db.conversations, db.messages},
    ).get();
    return rows.map(_summary).toList();
  }

  @override
  Future<List<ChatMessage>> messages(String conversationId) async {
    final rows = await (db.select(db.messages)
          ..where((m) => m.conversationId.equals(conversationId))
          ..orderBy([(m) => OrderingTerm.asc(m.createdAt)]))
        .get();
    return rows
        .map(
          (r) => ChatMessage(
            id: r.id,
            author: r.author == 'user' ? ChatAuthor.user : ChatAuthor.aurix,
            text: r.body,
            createdAt: r.createdAt,
            state: MessageState.values.firstWhere(
              (s) => s.name == r.state,
              orElse: () => MessageState.done,
            ),
            engine: AiEngine.fromName(r.engine),
            error: r.error,
            errorKind: AiErrorKind.values
                .where((k) => k.name == r.errorKind)
                .firstOrNull,
            notice: r.notice,
          ),
        )
        .toList();
  }

  @override
  Future<void> createConversation(String id, String title, DateTime at) =>
      db.into(db.conversations).insertOnConflictUpdate(
            ConversationsCompanion.insert(
              id: id,
              title: title,
              createdAt: at,
              updatedAt: at,
            ),
          );

  @override
  Future<void> saveMessage(String conversationId, ChatMessage m) =>
      db.transaction(() async {
        await db.into(db.messages).insertOnConflictUpdate(
              MessagesCompanion.insert(
                id: m.id,
                conversationId: conversationId,
                author: m.isUser ? 'user' : 'aurix',
                body: m.text,
                createdAt: m.createdAt,
                state: m.state.name,
                engine: Value(m.engine?.name),
                error: Value(m.error),
                errorKind: Value(m.errorKind?.name),
                notice: Value(m.notice),
              ),
            );
        await (db.update(db.conversations)
              ..where((c) => c.id.equals(conversationId)))
            .write(ConversationsCompanion(updatedAt: Value(m.createdAt)));
      });

  @override
  Future<void> deleteMessage(String messageId) =>
      (db.delete(db.messages)..where((m) => m.id.equals(messageId))).go();

  @override
  Future<void> rename(String conversationId, String title) =>
      (db.update(db.conversations)..where((c) => c.id.equals(conversationId)))
          .write(ConversationsCompanion(title: Value(title)));

  @override
  Future<void> setPinned(String conversationId, bool pinned) =>
      (db.update(db.conversations)..where((c) => c.id.equals(conversationId)))
          .write(ConversationsCompanion(pinned: Value(pinned)));

  @override
  Future<void> deleteConversation(String conversationId) =>
      db.transaction(() async {
        await (db.delete(db.messages)
              ..where((m) => m.conversationId.equals(conversationId)))
            .go();
        await (db.delete(db.conversations)
              ..where((c) => c.id.equals(conversationId)))
            .go();
      });

  @override
  Future<void> deleteAll() => db.transaction(() async {
        await db.delete(db.messages).go();
        await db.delete(db.conversations).go();
      });
}

/// Keeps chats in memory only (tests).
class MemoryChatRepository implements ChatRepository {
  final Map<String, ConversationSummary> _conversations = {};
  final Map<String, List<(String, ChatMessage)>> _messages = {};
  final _changes = StreamController<void>.broadcast();

  List<ConversationSummary> _list([String query = '']) {
    final q = query.trim().toLowerCase();
    final list = _conversations.values
        .map((c) {
          final msgs = _messages[c.id] ?? const [];
          return ConversationSummary(
            id: c.id,
            title: c.title,
            updatedAt: c.updatedAt,
            pinned: c.pinned,
            preview: msgs.isEmpty ? '' : _preview(msgs.last.$2.text),
            messageCount: msgs.length,
          );
        })
        .where(
          (c) =>
              q.isEmpty ||
              c.title.toLowerCase().contains(q) ||
              (_messages[c.id] ?? const [])
                  .any((m) => m.$2.text.toLowerCase().contains(q)),
        )
        .toList()
      ..sort((a, b) {
        if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
        return b.updatedAt.compareTo(a.updatedAt);
      });
    return list;
  }

  void _changed() => _changes.add(null);

  @override
  Stream<List<ConversationSummary>> watchConversations() async* {
    yield _list();
    await for (final _ in _changes.stream) {
      yield _list();
    }
  }

  @override
  Future<List<ConversationSummary>> search(String query) async => _list(query);

  @override
  Future<List<ChatMessage>> messages(String conversationId) async =>
      [for (final m in _messages[conversationId] ?? const []) m.$2];

  @override
  Future<void> createConversation(String id, String title, DateTime at) async {
    _conversations[id] =
        ConversationSummary(id: id, title: title, updatedAt: at);
    _changed();
  }

  @override
  Future<void> saveMessage(String conversationId, ChatMessage message) async {
    final list = _messages.putIfAbsent(conversationId, () => []);
    final i = list.indexWhere((m) => m.$2.id == message.id);
    if (i >= 0) {
      list[i] = (conversationId, message);
    } else {
      list.add((conversationId, message));
    }
    final c = _conversations[conversationId];
    if (c != null) {
      _conversations[conversationId] = ConversationSummary(
        id: c.id,
        title: c.title,
        updatedAt: message.createdAt,
        pinned: c.pinned,
      );
    }
    _changed();
  }

  @override
  Future<void> deleteMessage(String messageId) async {
    for (final list in _messages.values) {
      list.removeWhere((m) => m.$2.id == messageId);
    }
    _changed();
  }

  @override
  Future<void> rename(String conversationId, String title) async {
    final c = _conversations[conversationId];
    if (c == null) return;
    _conversations[conversationId] = ConversationSummary(
      id: c.id,
      title: title,
      updatedAt: c.updatedAt,
      pinned: c.pinned,
    );
    _changed();
  }

  @override
  Future<void> setPinned(String conversationId, bool pinned) async {
    final c = _conversations[conversationId];
    if (c == null) return;
    _conversations[conversationId] = ConversationSummary(
      id: c.id,
      title: c.title,
      updatedAt: c.updatedAt,
      pinned: pinned,
    );
    _changed();
  }

  @override
  Future<void> deleteConversation(String conversationId) async {
    _conversations.remove(conversationId);
    _messages.remove(conversationId);
    _changed();
  }

  @override
  Future<void> deleteAll() async {
    _conversations.clear();
    _messages.clear();
    _changed();
  }
}

/// The app database. Opened lazily, encrypted with a key from the
/// phone's secure storage.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase(openAppDatabase(ref.watch(secretStoreProvider)));
  ref.onDispose(db.close);
  return db;
});

final chatRepositoryProvider = Provider<ChatRepository>(
  (ref) => DriftChatRepository(ref.watch(appDatabaseProvider)),
);

/// The chat history list, newest (and pinned) first.
final conversationsProvider = StreamProvider<List<ConversationSummary>>(
  (ref) => ref.watch(chatRepositoryProvider).watchConversations(),
);
