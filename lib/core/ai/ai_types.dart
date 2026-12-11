import 'package:flutter/foundation.dart';

/// Who said a line in the conversation sent to the AI.
enum AiRole { user, assistant }

/// One line of the conversation sent to the AI.
@immutable
class AiTurn {
  const AiTurn(this.role, this.text);

  final AiRole role;
  final String text;
}

/// Everything an AI service needs to answer.
@immutable
class AiRequest {
  const AiRequest({
    required this.system,
    required this.turns,
    this.temperature = 0.7,
    this.maxOutputTokens = 2048,
  });

  /// Instructions: who AURIX is, the user's name, language and style.
  final String system;

  /// The conversation so far, oldest first; the last one is the question.
  final List<AiTurn> turns;
  final double temperature;
  final int maxOutputTokens;

  String get lastUserText => turns
      .lastWhere(
        (t) => t.role == AiRole.user,
        orElse: () => const AiTurn(AiRole.user, ''),
      )
      .text;
}

/// Which brain answered.
enum AiEngine {
  gemini('Gemini'),
  groq('Groq'),
  offline('Offline'),
  demo('Demo');

  const AiEngine(this.label);

  final String label;

  static AiEngine? fromName(String? name) {
    for (final e in AiEngine.values) {
      if (e.name == name) return e;
    }
    return null;
  }
}

/// Pieces of a streamed answer.
sealed class AiEvent {
  const AiEvent();
}

/// The answer has started, from this engine.
class AiStarted extends AiEvent {
  const AiStarted(this.engine);

  final AiEngine engine;
}

/// More text of the answer.
class AiText extends AiEvent {
  const AiText(this.delta);

  final String delta;
}

/// Something the user should know, such as "Gemini is busy, Groq answered".
class AiNotice extends AiEvent {
  const AiNotice(this.message);

  final String message;
}

enum AiErrorKind {
  /// No key saved for any service.
  noKey,

  /// The service says the key is wrong or not allowed.
  badKey,

  /// Too many requests (free plan limit); try again later or use backup.
  rateLimited,

  /// No internet, or the service could not be reached.
  network,

  /// The service took too long.
  timeout,

  /// The service had a problem on its side.
  server,

  /// The answer was blocked by the service's safety filter.
  blocked,

  /// Anything else.
  unknown,
}

/// A failure from an AI service, with a message fit to show the user.
class AiException implements Exception {
  const AiException(this.kind, this.message, {this.statusCode});

  final AiErrorKind kind;
  final String message;
  final int? statusCode;

  /// Worth trying the backup service for.
  bool get canFallBack => switch (kind) {
        AiErrorKind.rateLimited ||
        AiErrorKind.network ||
        AiErrorKind.timeout ||
        AiErrorKind.server ||
        AiErrorKind.badKey ||
        AiErrorKind.unknown =>
          true,
        AiErrorKind.noKey || AiErrorKind.blocked => false,
      };

  @override
  String toString() => 'AiException($kind, $statusCode): $message';
}
