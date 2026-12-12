import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'ai_types.dart';
import 'http_support.dart';

/// Talks to Google's Gemini API directly over HTTPS (no SDK), streaming the
/// answer. The key goes in a header, never in the address.
class GeminiClient {
  GeminiClient(this._http, {String? model}) : model = model ?? defaultModel;

  final http.Client _http;

  /// Model in use. "gemini-flash-latest" always points to Google's newest
  /// Flash model, so AURIX keeps working when old models are switched off.
  String model;

  static const String defaultModel = 'gemini-flash-latest';

  /// Room for thinking plus the answer (see [body]).
  static const int minOutputTokens = 8192;

  /// Send the key in the link (?key=) instead of the x-goog-api-key header.
  /// Google's newer "AQ." auth keys are refused in one place by some
  /// accounts, so AURIX tries the other place once and keeps what works.
  bool keyInQuery = false;

  /// The link and headers that carry [apiKey] one way or the other.
  static ({Uri uri, Map<String, String> headers}) authFor(
    Uri uri,
    String apiKey, {
    required bool inQuery,
  }) {
    final key = apiKey.trim();
    if (!inQuery) return (uri: uri, headers: {'x-goog-api-key': key});
    return (
      uri: uri.replace(queryParameters: {...uri.queryParameters, 'key': key}),
      headers: const <String, String>{},
    );
  }

  /// True when an AQ key was refused and the other way is worth one try.
  static bool shouldRetryAuth(int status, String apiKey) =>
      (status == 400 || status == 401 || status == 403) &&
      apiKey.trim().toUpperCase().startsWith('AQ');
  static const String _base =
      'https://generativelanguage.googleapis.com/v1beta';

  /// The request body Gemini expects.
  static Map<String, Object?> body(AiRequest request) {
    // Gemini wants user and model turns to alternate, starting with user.
    final contents = <Map<String, Object?>>[];
    for (final turn in request.turns) {
      final role = turn.role == AiRole.user ? 'user' : 'model';
      if (turn.text.trim().isEmpty) continue;
      if (contents.isEmpty && role == 'model') continue;
      if (contents.isNotEmpty && contents.last['role'] == role) {
        final parts = contents.last['parts'] as List<Map<String, Object?>>;
        parts.add({'text': turn.text});
      } else {
        contents.add({
          'role': role,
          'parts': <Map<String, Object?>>[
            {'text': turn.text},
          ],
        });
      }
    }
    return {
      if (request.system.isNotEmpty)
        'systemInstruction': {
          'parts': [
            {'text': request.system},
          ],
        },
      'contents': contents,
      'generationConfig': {
        'temperature': request.temperature,
        // Newer Flash models "think" first, and thinking counts against
        // this limit; a small limit left them with no words for the
        // answer. The reply length setting still keeps answers short.
        'maxOutputTokens': request.maxOutputTokens < minOutputTokens
            ? minOutputTokens
            : request.maxOutputTokens,
      },
    };
  }

  /// Text pieces in one streamed chunk (thinking parts are skipped).
  static String textOf(Map<String, Object?> chunk) {
    final candidates = chunk['candidates'];
    if (candidates is! List || candidates.isEmpty) return '';
    final content = (candidates.first as Map)['content'];
    if (content is! Map) return '';
    final parts = content['parts'];
    if (parts is! List) return '';
    final out = StringBuffer();
    for (final part in parts) {
      if (part is Map && part['thought'] != true && part['text'] is String) {
        out.write(part['text']);
      }
    }
    return out.toString();
  }

  /// Why Gemini refused, if it did ("SAFETY", "PROHIBITED_CONTENT", …).
  static String? blockReasonOf(Map<String, Object?> chunk) {
    final feedback = chunk['promptFeedback'];
    if (feedback is Map && feedback['blockReason'] is String) {
      return feedback['blockReason'] as String;
    }
    final candidates = chunk['candidates'];
    if (candidates is List && candidates.isNotEmpty) {
      final reason = (candidates.first as Map)['finishReason'];
      if (reason is String &&
          const {'SAFETY', 'PROHIBITED_CONTENT', 'BLOCKLIST', 'SPII'}
              .contains(reason)) {
        return reason;
      }
    }
    return null;
  }

  /// Streams the answer as text pieces. Throws AiException on failure.
  Stream<String> stream(AiRequest request, String apiKey) async* {
    final payload = jsonEncode(body(request));
    Future<http.StreamedResponse> send(bool inQuery) {
      final auth = authFor(
        Uri.parse('$_base/models/$model:streamGenerateContent?alt=sse'),
        apiKey,
        inQuery: inQuery,
      );
      final req = http.Request('POST', auth.uri)
        ..headers.addAll({'content-type': 'application/json', ...auth.headers})
        ..body = payload;
      return _http.send(req).timeout(firstByteTimeout);
    }

    http.StreamedResponse res;
    try {
      res = await send(keyInQuery);
      if (shouldRetryAuth(res.statusCode, apiKey)) {
        await res.stream.drain<void>().catchError((_) {});
        final retry = await send(!keyInQuery);
        if (retry.statusCode == 200) keyInQuery = !keyInQuery;
        res = retry;
      }
    } catch (e) {
      throw mapNetworkError('Gemini', e);
    }
    if (res.statusCode != 200) {
      final text = await res.stream.bytesToString().catchError((_) => '');
      throw errorForStatus('Gemini', res.statusCode, text);
    }

    var gotText = false;
    String? finish;
    try {
      await for (final data in sseData(res.stream)) {
        final Object? json;
        try {
          json = jsonDecode(data);
        } catch (_) {
          continue;
        }
        if (json is! Map<String, Object?>) continue;
        final blocked = blockReasonOf(json);
        if (blocked != null && !gotText) {
          throw const AiException(
            AiErrorKind.blocked,
            'Gemini\'s safety filter stopped this answer. Try asking in a '
            'different way.',
          );
        }
        final c = json['candidates'];
        if (c is List && c.isNotEmpty && c.first is Map) {
          final r = (c.first as Map)['finishReason'];
          if (r is String) finish = r;
        }
        final text = textOf(json);
        if (text.isNotEmpty) {
          gotText = true;
          yield text;
        }
      }
    } catch (e) {
      throw mapNetworkError('Gemini', e);
    }
    if (!gotText) {
      throw AiException(
        AiErrorKind.server,
        finish == null || finish == 'STOP'
            ? 'Gemini sent an empty answer. Try again.'
            : 'Gemini sent an empty answer ($finish). Try again.',
      );
    }
  }

  /// Lists the Gemini models this key can use for chat, best first.
  Future<List<String>> chatModels(String apiKey) async {
    Future<http.Response> get(bool inQuery) {
      final auth = authFor(
        Uri.parse('$_base/models?pageSize=200'),
        apiKey,
        inQuery: inQuery,
      );
      return _http
          .get(auth.uri, headers: auth.headers)
          .timeout(firstByteTimeout);
    }

    http.Response res;
    try {
      res = await get(keyInQuery);
      if (shouldRetryAuth(res.statusCode, apiKey)) {
        final retry = await get(!keyInQuery);
        if (retry.statusCode == 200) keyInQuery = !keyInQuery;
        res = retry;
      }
    } catch (e) {
      throw mapNetworkError('Gemini', e);
    }
    if (res.statusCode != 200) {
      throw errorForStatus('Gemini', res.statusCode, res.body);
    }
    final json = jsonDecode(res.body) as Map<String, Object?>;
    final models = (json['models'] as List? ?? const [])
        .whereType<Map>()
        .where(
          (m) => (m['supportedGenerationMethods'] as List? ?? const [])
              .contains('generateContent'),
        )
        .map((m) => (m['name'] as String).replaceFirst('models/', ''))
        .toList();
    return rankModels(models);
  }

  /// Picks chat models: Flash first (fast, free), newest version first,
  /// skipping image, speech, live, embedding and preview models.
  static List<String> rankModels(List<String> names) {
    const skip = [
      'image',
      'tts',
      'live',
      'embed',
      'audio',
      'vision',
      'transcribe',
      'robotics',
      'computer-use',
      'aqa',
      'banana',
      'omni',
    ];
    final chat = names
        .where((n) => n.startsWith('gemini'))
        .where((n) => !skip.any(n.contains))
        .toList();
    double version(String n) {
      final m = RegExp(r'gemini-(\d+(?:\.\d+)?)').firstMatch(n);
      return m == null ? 0 : double.parse(m.group(1)!);
    }

    int score(String n) {
      var s = 0;
      if (n.contains('latest')) s += 50;
      if (n.contains('flash')) s += 30;
      if (n.contains('lite')) s -= 10;
      if (n.contains('preview') || n.contains('exp')) s -= 25;
      if (n.contains('pro')) s -= 5;
      return s;
    }

    chat.sort((a, b) {
      final byScore = score(b).compareTo(score(a));
      if (byScore != 0) return byScore;
      return version(b).compareTo(version(a));
    });
    return chat;
  }
}
