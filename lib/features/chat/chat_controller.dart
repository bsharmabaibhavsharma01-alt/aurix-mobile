import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ai/ai_gateway.dart';
import '../../core/ai/ai_types.dart';
import '../../core/settings/settings_controller.dart';
import 'chat_message.dart';

/// Current time; tests replace it with a fixed clock.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

@immutable
class ChatState {
  const ChatState({this.messages = const []});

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

  @override
  ChatState build() {
    ref.onDispose(() => _reply?.cancel());
    return const ChatState();
  }

  DateTime _now() => ref.read(clockProvider)();

  String _newId() {
    _counter++;
    return '${_now().microsecondsSinceEpoch}-$_counter';
  }

  /// The instructions sent with every question. Days 19–20 replace this
  /// with the personality and reply-language builder.
  String systemPrompt() {
    final settings = ref.read(settingsProvider);
    final name = settings.firstName;
    final now = _now();
    return [
      'You are AURIX, a friendly personal AI life assistant on a phone.',
      if (name.isNotEmpty) 'The user\'s name is $name.',
      'Current date and time: ${now.toIso8601String()}.',
      'Keep answers clear and useful. Use short paragraphs and bullet points '
          'when they help.',
    ].join('\n');
  }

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
    state = ChatState(messages: [...state.messages, user]);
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
    state = ChatState(messages: [...state.messages, answer]);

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
      },
      cancelOnError: true,
    );
  }

  void _update(String id, ChatMessage Function(ChatMessage) change) {
    state = ChatState(
      messages: [
        for (final m in state.messages) m.id == id ? change(m) : m,
      ],
    );
  }

  /// Stops the answer being written; keeps what is there.
  void stop() {
    final last = state.messages.isEmpty ? null : state.messages.last;
    _reply?.cancel();
    _reply = null;
    if (last != null && last.isStreaming) {
      _update(
        last.id,
        (m) => m.copyWith(text: m.text.trimRight(), state: MessageState.stopped),
      );
    }
  }

  /// Asks again: removes the last AURIX answer and writes a new one.
  void retry() {
    if (state.isReplying || state.messages.isEmpty) return;
    final messages = [...state.messages];
    if (!messages.last.isUser) messages.removeLast();
    if (messages.isEmpty || !messages.last.isUser) return;
    state = ChatState(messages: messages);
    _startReply();
  }

  void delete(String id) {
    if (state.isReplying && state.messages.last.id == id) stop();
    state = ChatState(
      messages: state.messages.where((m) => m.id != id).toList(),
    );
  }

  /// Starts a fresh conversation.
  void clear() {
    stop();
    state = const ChatState();
  }
}
