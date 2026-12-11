import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ai/ai_gateway.dart';
import '../../core/ai/ai_types.dart';
import '../../core/ai/persona.dart';
import '../../core/ai/prompt_builder.dart';
import '../../core/safety/safety.dart';
import '../../core/settings/settings_controller.dart';
import 'chat_message.dart';
import 'chat_repository.dart';

/// Current time; tests replace it with a fixed clock.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

@immutable
class ChatState {
  const ChatState({this.conversationId, this.messages = const []});

  /// The saved conversation shown; null for a new chat not yet saved.
  final String? conversationId;

  /// Oldest first.
  final List<ChatMessage> messages;

  bool get isReplying => messages.isNotEmpty && messages.last.isStreaming;
  bool get isEmpty => messages.isEmpty;
}

/// Longest message the user can send, in characters.
const int maxMessageLength = 4000;

/// How many earlier messages go to the AI with each question.
const int historyLimit = 20;

final chatProvider =
    NotifierProvider<ChatController, ChatState>(ChatController.new);

class ChatController extends Notifier<ChatState> {
  StreamSubscription<AiEvent>? _reply;
  int _counter = 0;

  /// Saves run one after another, in order.
  Future<void> _saving = Future.value();

  ChatRepository get _repo => ref.read(chatRepositoryProvider);

  void _queue(Future<void> Function() save) {
    _saving = _saving.then((_) => save()).catchError((Object e) {
      debugPrint('Chat save failed: $e');
    });
  }

  /// Waits for pending saves (tests, and before opening another chat).
  Future<void> flush() => _saving;

  ChatState _with(List<ChatMessage> messages) =>
      ChatState(conversationId: state.conversationId, messages: messages);

  @override
  ChatState build() {
    ref.onDispose(() => _reply?.cancel());
    ref.listen(safetyProvider, (previous, next) {
      if (next.emergencyStop) stop();
    });
    return const ChatState();
  }

  DateTime _now() => ref.read(clockProvider)();

  String _newId() {
    _counter++;
    return '${_now().microsecondsSinceEpoch}-$_counter';
  }

  /// The instructions sent with every question: personality, reply
  /// language and length, the user's name and notes, and the date.
  String systemPrompt() => buildSystemPrompt(
        settings: ref.read(settingsProvider),
        persona: ref.read(personaProvider),
        now: _now(),
      );

  /// Sends the user's message and starts AURIX's answer.
  void send(String text) {
    final clean = text.trim();
    if (clean.isEmpty || state.isReplying) return;
    final limited = clean.length > maxMessageLength
        ? clean.substring(0, maxMessageLength)
        : clean;
    final user = ChatMessage(
      id: _newId(),
      author: ChatAuthor.user,
      text: limited,
      createdAt: _now(),
    );
    var id = state.conversationId;
    if (id == null) {
      id = 'c-${_newId()}';
      final newId = id;
      final title = titleFrom(limited);
      final at = user.createdAt;
      _queue(() => _repo.createConversation(newId, title, at));
    }
    final conversation = id;
    state = ChatState(conversationId: id, messages: [...state.messages, user]);
    _queue(() => _repo.saveMessage(conversation, user));
    if (ref.read(safetyProvider).emergencyStop) {
      final blocked = ChatMessage(
        id: _newId(),
        author: ChatAuthor.aurix,
        text: '',
        createdAt: _now(),
        state: MessageState.failed,
        error: 'Emergency stop is on, so AURIX is not answering. Turn it off '
            'in Settings → Safety.',
        errorKind: AiErrorKind.blocked,
      );
      state = _with([...state.messages, blocked]);
      return;
    }
    _startReply();
  }

  void _startReply() {
    final history = state.messages
        .where((m) => m.state != MessageState.failed && m.text.isNotEmpty)
        .toList();
    final turns = history
        .skip(history.length > historyLimit ? history.length - historyLimit : 0)
        .map(
          (m) => AiTurn(m.isUser ? AiRole.user : AiRole.assistant, m.text),
        )
        .toList();

    final answer = ChatMessage(
      id: _newId(),
      author: ChatAuthor.aurix,
      text: '',
      createdAt: _now(),
      state: MessageState.streaming,
    );
    state = _with([...state.messages, answer]);

    final request = AiRequest(system: systemPrompt(), turns: turns);
    final buffer = StringBuffer();
    _reply = ref.read(aiGatewayProvider).reply(request).listen(
      (event) {
        switch (event) {
          case AiStarted(:final engine):
            _update(answer.id, (m) => m.copyWith(engine: engine));
          case AiText(:final delta):
            buffer.write(delta);
            final text = buffer.toString();
            _update(answer.id, (m) => m.copyWith(text: text));
          case AiNotice(:final message):
            _update(answer.id, (m) => m.copyWith(notice: message));
        }
      },
      onError: (Object error) {
        final e = error is AiException
            ? error
            : const AiException(
                AiErrorKind.unknown,
                'Something went wrong. Please try again.',
              );
        _update(
          answer.id,
          (m) => m.copyWith(
            text: buffer.toString().trimRight(),
            state: MessageState.failed,
            error: e.message,
            errorKind: e.kind,
          ),
        );
        _reply = null;
        _saveAnswer(answer.id);
      },
      onDone: () {
        _update(
          answer.id,
          (m) => m.isStreaming
              ? m.copyWith(
                  text: buffer.toString().trimRight(),
                  state: MessageState.done,
                )
              : m,
        );
        _reply = null;
        _saveAnswer(answer.id);
      },
      cancelOnError: true,
    );
  }

  void _update(String id, ChatMessage Function(ChatMessage) change) {
    state = _with([
      for (final m in state.messages) m.id == id ? change(m) : m,
    ]);
  }

  /// Saves a finished, stopped or failed answer (empty ones are skipped).
  void _saveAnswer(String id) {
    final conversation = state.conversationId;
    final message = state.messages.where((m) => m.id == id).firstOrNull;
    if (conversation == null || message == null) return;
    if (message.isStreaming) return;
    if (message.text.isEmpty && message.state != MessageState.failed) return;
    _queue(() => _repo.saveMessage(conversation, message));
  }

  /// Stops the answer being written; keeps what is there.
  void stop() {
    final last = state.messages.isEmpty ? null : state.messages.last;
    _reply?.cancel();
    _reply = null;
    if (last != null && last.isStreaming) {
      _update(
        last.id,
        (m) =>
            m.copyWith(text: m.text.trimRight(), state: MessageState.stopped),
      );
      _saveAnswer(last.id);
    }
  }

  /// Asks again: removes the last AURIX answer and writes a new one.
  void retry() {
    if (state.isReplying || state.messages.isEmpty) return;
    final messages = [...state.messages];
    if (!messages.last.isUser) {
      final removed = messages.removeLast();
      _queue(() => _repo.deleteMessage(removed.id));
    }
    if (messages.isEmpty || !messages.last.isUser) return;
    state = _with(messages);
    _startReply();
  }

  void delete(String id) {
    if (state.isReplying && state.messages.last.id == id) stop();
    state = _with(state.messages.where((m) => m.id != id).toList());
    _queue(() => _repo.deleteMessage(id));
  }

  /// Starts a fresh conversation. The old one stays in the history.
  void newChat() {
    stop();
    state = const ChatState();
  }

  /// Opens a saved conversation from the history.
  Future<void> open(String conversationId) async {
    stop();
    await flush();
    final messages = await _repo.messages(conversationId);
    state = ChatState(conversationId: conversationId, messages: messages);
  }

  /// Called when conversations are deleted from the history.
  void forget(String? conversationId) {
    if (conversationId == null || state.conversationId == conversationId) {
      newChat();
    }
  }
}
