import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'ai_types.dart';
import 'http_support.dart';

/// Talks to Groq's OpenAI-style chat API over HTTPS, streaming the answer.
/// Groq is AURIX's backup brain: very fast, with a free plan.
class GroqClient {
  GroqClient(this._http, {String? model}) : model = model ?? defaultModel;

  final http.Client _http;
  String model;

  static const String defaultModel = 'llama-3.3-70b-versatile';
  static const String _base = 'https://api.groq.com/openai/v1';

  /// Preferred models, best first, used when the current one is retired.
  static const List<String> preferred = [
    'llama-3.3-70b-versatile',
    'openai/gpt-oss-120b',
    'openai/gpt-oss-20b',
    'llama-3.1-8b-instant',
  ];

  static Map<String, Object?> body(AiRequest request, String model) => {
        'model': model,
        'stream': true,
        'temperature': request.temperature,
        'max_completion_tokens': request.maxOutputTokens,
        'messages': [
          if (request.system.isNotEmpty)
            {'role': 'system', 'content': request.system},
          for (final t in request.turns)
            if (t.text.trim().isNotEmpty)
              {
                'role': t.role == AiRole.user ? 'user' : 'assistant',
                'content': t.text,
              },
        ],
      };

  /// The text in one streamed chunk.
  static String textOf(Map<String, Object?> chunk) {
    final choices = chunk['choices'];
    if (choices is! List || choices.isEmpty) return '';
    final delta = (choices.first as Map)['delta'];
    if (delta is! Map) return '';
    final content = delta['content'];
    return content is String ? content : '';
  }

  /// The model is retired or unknown.
  static bool isModelGone(AiException e, String body) =>
      e.statusCode == 404 ||
      body.contains('model_decommissioned') ||
      body.contains('model_not_found');

  Stream<String> stream(AiRequest request, String apiKey) async* {
    final req = http.Request('POST', Uri.parse('$_base/chat/completions'))
      ..headers.addAll({
        'content-type': 'application/json',
        'authorization': 'Bearer $apiKey',
      })
      ..body = jsonEncode(body(request, model));

    http.StreamedResponse res;
    try {
      res = await _http.send(req).timeout(firstByteTimeout);
    } catch (e) {
      throw mapNetworkError('Groq', e);
    }
    if (res.statusCode != 200) {
      final text = await res.stream.bytesToString().catchError((_) => '');
      final error = errorForStatus('Groq', res.statusCode, text);
      if (isModelGone(error, text)) {
        throw AiException(
          AiErrorKind.unknown,
          'Groq retired the model $model.',
          statusCode: 404,
        );
      }
      throw error;
    }

    var gotText = false;
    try {
      await for (final data in sseData(res.stream)) {
        final Object? json;
        try {
          json = jsonDecode(data);
        } catch (_) {
          continue;
        }
        if (json is! Map<String, Object?>) continue;
        if (json['error'] != null) {
          throw AiException(
            AiErrorKind.server,
            'Groq stopped: ${errorMessageFrom(data) ?? 'unknown problem'}',
          );
        }
        final text = textOf(json);
        if (text.isNotEmpty) {
          gotText = true;
          yield text;
        }
      }
    } catch (e) {
      throw mapNetworkError('Groq', e);
    }
    if (!gotText) {
      throw const AiException(
        AiErrorKind.server,
        'Groq sent an empty answer. Try again.',
      );
    }
  }

  /// Chat models this key can use, best first.
  Future<List<String>> chatModels(String apiKey) async {
    final http.Response res;
    try {
      res = await _http.get(
        Uri.parse('$_base/models'),
        headers: {'authorization': 'Bearer $apiKey'},
      ).timeout(firstByteTimeout);
    } catch (e) {
      throw mapNetworkError('Groq', e);
    }
    if (res.statusCode != 200) {
      throw errorForStatus('Groq', res.statusCode, res.body);
    }
    final json = jsonDecode(res.body) as Map<String, Object?>;
    final ids = (json['data'] as List? ?? const [])
        .whereType<Map>()
        .where((m) => m['active'] != false)
        .map((m) => m['id'] as String)
        .where(
          (id) => !const ['whisper', 'tts', 'guard', 'embed', 'orpheus']
              .any(id.contains),
        )
        .toList();
    ids.sort((a, b) {
      int rank(String id) {
        final i = preferred.indexOf(id);
        return i == -1 ? preferred.length : i;
      }

      return rank(a).compareTo(rank(b));
    });
    return ids;
  }
}
