import 'package:flutter/foundation.dart';

import '../../core/ai/ai_types.dart';

enum ChatAuthor { user, aurix }

enum MessageState {
  /// AURIX is still writing this answer.
  streaming,

  /// Finished normally.
  done,

  /// The user tapped stop; the text so far is kept.
  stopped,

  /// Something went wrong; [ChatMessage.error] says what.
  failed,
}

/// One bubble in the chat.
@immutable
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.author,
    required this.text,
    required this.createdAt,
    this.state = MessageState.done,
    this.engine,
    this.error,
    this.errorKind,
    this.notice,
  });

  final String id;
  final ChatAuthor author;
  final String text;
  final DateTime createdAt;
  final MessageState state;

  /// Which brain wrote an AURIX answer.
  final AiEngine? engine;

  /// User-facing error text when [state] is failed.
  final String? error;
  final AiErrorKind? errorKind;

  /// A small note shown under the answer (for example "Gemini was busy").
  final String? notice;

  bool get isUser => author == ChatAuthor.user;
  bool get isStreaming => state == MessageState.streaming;

  ChatMessage copyWith({
    String? text,
    MessageState? state,
    AiEngine? engine,
    String? error,
    AiErrorKind? errorKind,
    String? notice,
  }) =>
      ChatMessage(
        id: id,
        author: author,
        text: text ?? this.text,
        createdAt: createdAt,
        state: state ?? this.state,
        engine: engine ?? this.engine,
        error: error ?? this.error,
        errorKind: errorKind ?? this.errorKind,
        notice: notice ?? this.notice,
      );
}
