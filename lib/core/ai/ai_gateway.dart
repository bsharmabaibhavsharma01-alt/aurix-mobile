import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ai_types.dart';

/// AURIX's own AI gateway: the chat asks it for an answer and it decides
/// which brain replies (Gemini first, Groq as backup, offline replies when
/// neither can answer).
abstract interface class AiGateway {
  Stream<AiEvent> reply(AiRequest request);
}

/// Stand-in used until the real brains are connected: answers with a fixed
/// message, streamed word by word so the chat screen can be tried.
class DemoGateway implements AiGateway {
  const DemoGateway({this.wordDelay = const Duration(milliseconds: 35)});

  final Duration wordDelay;

  @override
  Stream<AiEvent> reply(AiRequest request) async* {
    yield const AiStarted(AiEngine.demo);
    final question = request.lastUserText.trim();
    final text = 'The chat screen is ready. You asked: **"$question"**\n\n'
        'Real answers start when the AI gateway arrives:\n'
        '- **Days 11–13:** Gemini, the main brain\n'
        '- **Days 14–15:** Groq backup and offline replies\n\n'
        'Add your free Gemini key in **Settings** to be ready.';
    for (final word in text.split(' ')) {
      await Future<void>.delayed(wordDelay);
      yield AiText('$word ');
    }
  }
}

final aiGatewayProvider = Provider<AiGateway>((ref) => const DemoGateway());
