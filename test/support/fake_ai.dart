import 'dart:async';

import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/ai/ai_types.dart';

/// A gateway the test controls: each reply() gives a new StreamController.
class FakeGateway implements AiGateway {
  final List<AiRequest> requests = [];
  final List<StreamController<AiEvent>> replies = [];

  StreamController<AiEvent> get last => replies.last;

  @override
  Stream<AiEvent> reply(AiRequest request) {
    requests.add(request);
    final c = StreamController<AiEvent>();
    replies.add(c);
    return c.stream;
  }
}

/// Answers every question at once with a fixed text.
class ScriptedGateway implements AiGateway {
  ScriptedGateway(this.answer, {this.engine = AiEngine.gemini});

  final String answer;
  final AiEngine engine;
  final List<AiRequest> requests = [];

  @override
  Stream<AiEvent> reply(AiRequest request) async* {
    requests.add(request);
    yield AiStarted(engine);
    yield AiText(answer);
  }
}
