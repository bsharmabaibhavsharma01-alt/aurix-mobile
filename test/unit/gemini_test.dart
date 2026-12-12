import 'dart:convert';
import 'dart:io';

import 'package:aurix/core/ai/ai_keys.dart';
import 'package:aurix/core/ai/ai_types.dart';
import 'package:aurix/core/ai/aurix_gateway.dart';
import 'package:aurix/core/ai/gemini_client.dart';
import 'package:aurix/core/ai/groq_client.dart';
import 'package:aurix/core/ai/offline_brain.dart';
import 'package:aurix/core/ai/http_support.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _request = AiRequest(
  system: 'You are AURIX.',
  turns: [
    AiTurn(AiRole.user, 'Hi'),
    AiTurn(AiRole.assistant, 'Hello!'),
    AiTurn(AiRole.user, 'Plan my day'),
  ],
);

String _sse(List<Map<String, Object?>> chunks) =>
    chunks.map((c) => 'data: ${jsonEncode(c)}\r\n\r\n').join();

Map<String, Object?> _chunk(String text, {bool thought = false}) => {
      'candidates': [
        {
          'content': {
            'role': 'model',
            'parts': [
              {'text': text, if (thought) 'thought': true},
            ],
          },
        },
      ],
    };

MockClient _streaming(int status, String body,
        {void Function(http.BaseRequest)? seen}) =>
    MockClient.streaming((request, bodyStream) async {
      seen?.call(request);
      return http.StreamedResponse(
        Stream.value(utf8.encode(body)),
        status,
      );
    });

void main() {
  group('Server-sent events', () {
    test('Data lines become events; comments and DONE are handled', () async {
      final body = ': keep-alive\n\ndata: one\n\ndata: two\ndata: lines\n\n'
          'data: [DONE]\n\ndata: never\n\n';
      final events = await sseData(Stream.value(utf8.encode(body))).toList();
      expect(events, ['one', 'two\nlines']);
    });
  });

  group('Gemini request and answer format', () {
    test('System prompt and alternating turns', () {
      final body = GeminiClient.body(const AiRequest(
        system: 'Be kind',
        turns: [
          AiTurn(AiRole.assistant, 'stray answer first'),
          AiTurn(AiRole.user, 'a'),
          AiTurn(AiRole.user, 'b'),
          AiTurn(AiRole.assistant, 'c'),
        ],
      ));
      expect(
        (body['systemInstruction'] as Map)['parts'],
        [
          {'text': 'Be kind'},
        ],
      );
      final contents = body['contents'] as List;
      expect(contents, hasLength(2));
      expect((contents[0] as Map)['role'], 'user');
      expect((contents[0] as Map)['parts'], hasLength(2));
      expect((contents[1] as Map)['role'], 'model');
    });

    test('Thinking parts are not shown', () {
      expect(GeminiClient.textOf(_chunk('secret', thought: true)), '');
      expect(GeminiClient.textOf(_chunk('Hello')), 'Hello');
      expect(GeminiClient.textOf(const {}), '');
    });

    test('Chat models are ranked Flash and newest first', () {
      final ranked = GeminiClient.rankModels([
        'gemini-1.5-pro',
        'gemini-3.6-flash',
        'gemini-3.8-flash',
        'gemini-3.8-flash-tts',
        'gemini-3.5-flash-lite',
        'gemini-flash-latest',
        'text-embedding-004',
        'gemini-3.1-flash-image',
      ]);
      expect(ranked.first, 'gemini-flash-latest');
      expect(ranked[1], 'gemini-3.8-flash');
      expect(ranked, isNot(contains('gemini-3.8-flash-tts')));
      expect(ranked, isNot(contains('text-embedding-004')));
      expect(ranked, isNot(contains('gemini-3.1-flash-image')));
    });
  });

  group('Gemini streaming', () {
    test('Text arrives piece by piece; the key goes in a header', () async {
      late http.BaseRequest sent;
      final client = GeminiClient(
        _streaming(
          200,
          _sse([
            _chunk('Namaste '),
            _chunk('hmm', thought: true),
            _chunk('Baibhav')
          ]),
          seen: (r) => sent = r,
        ),
      );
      final pieces = await client.stream(_request, 'AIzaKEY').toList();
      expect(pieces, ['Namaste ', 'Baibhav']);
      expect(sent.headers['x-goog-api-key'], 'AIzaKEY');
      expect(sent.url.toString(), isNot(contains('AIzaKEY')));
      expect(
          sent.url.path, endsWith('gemini-flash-latest:streamGenerateContent'));
      expect(sent.url.queryParameters['alt'], 'sse');
    });

    test('An AQ key refused in the header is tried once in the link',
        () async {
      final sent = <http.BaseRequest>[];
      final client = GeminiClient(
        MockClient.streaming((request, _) async {
          sent.add(request);
          final inLink = request.url.queryParameters['key'] == 'AQ.KEY';
          return http.StreamedResponse(
            Stream.value(utf8.encode(inLink
                ? _sse([_chunk('Ho gaya')])
                : '{"error":{"message":"ACCESS_TOKEN_TYPE_UNSUPPORTED"}}')),
            inLink ? 200 : 401,
          );
        }),
      );
      final pieces = await client.stream(_request, 'AQ.KEY').toList();
      expect(pieces, ['Ho gaya']);
      expect(sent, hasLength(2));
      expect(sent.first.headers['x-goog-api-key'], 'AQ.KEY');
      expect(sent.last.headers.containsKey('x-goog-api-key'), isFalse);
      expect(sent.last.url.queryParameters['alt'], 'sse');
      expect(client.keyInQuery, isTrue);

      // The next question goes straight to the way that worked.
      await client.stream(_request, 'AQ.KEY').toList();
      expect(sent, hasLength(3));
      expect(sent.last.url.queryParameters['key'], 'AQ.KEY');
    });

    test('An AIza key is not retried, and the reason is shown', () async {
      var calls = 0;
      final client = GeminiClient(
        MockClient.streaming((request, _) async {
          calls++;
          return http.StreamedResponse(
            Stream.value(utf8.encode(
                '{"error":{"message":"API key expired. Please renew."}}')),
            403,
          );
        }),
      );
      try {
        await client.stream(_request, 'AIzaKEY').toList();
        fail('should throw');
      } on AiException catch (e) {
        expect(e.kind, AiErrorKind.badKey);
        expect(e.message, contains('API key expired'));
      }
      expect(calls, 1);
    });

    test('Model list retries an AQ key in the link too', () async {
      final urls = <Uri>[];
      final client = GeminiClient(MockClient((request) async {
        urls.add(request.url);
        if (request.url.queryParameters['key'] != 'AQ.KEY') {
          return http.Response('{"error":{"message":"bad"}}', 401);
        }
        return http.Response(
          jsonEncode({
            'models': [
              {
                'name': 'models/gemini-flash-latest',
                'supportedGenerationMethods': ['generateContent'],
              },
            ],
          }),
          200,
        );
      }));
      expect(await client.chatModels('AQ.KEY'), ['gemini-flash-latest']);
      expect(urls, hasLength(2));
      expect(client.keyInQuery, isTrue);
    });

    Future<AiException> failure(int status, String body) async {
      final client = GeminiClient(_streaming(status, body));
      try {
        await client.stream(_request, 'k').toList();
      } on AiException catch (e) {
        return e;
      }
      fail('expected an AiException');
    }

    test('Wrong key, limits and server trouble have clear messages', () async {
      final bad = await failure(
        400,
        '{"error":{"code":400,"message":"API key not valid. Please pass a valid API key."}}',
      );
      expect(bad.kind, AiErrorKind.badKey);
      expect(bad.message, contains('Settings'));
      expect((await failure(429, '{}')).kind, AiErrorKind.rateLimited);
      expect((await failure(503, '')).kind, AiErrorKind.server);
      expect((await failure(403, '')).kind, AiErrorKind.badKey);
    });

    test('A safety block and an empty answer are reported', () async {
      final blocked = await failure(
        200,
        _sse([
          {
            'promptFeedback': {'blockReason': 'SAFETY'},
          },
        ]),
      );
      expect(blocked.kind, AiErrorKind.blocked);
      expect((await failure(200, '')).kind, AiErrorKind.server);
    });

    test('No internet becomes a network error', () async {
      final client = GeminiClient(
        MockClient((_) async => throw const SocketException('offline')),
      );
      expect(
        () => client.stream(_request, 'k').toList(),
        throwsA(isA<AiException>()
            .having((e) => e.kind, 'kind', AiErrorKind.network)),
      );
    });
  });

  group('Gateway', () {
    late SharedPreferences prefs;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
    });

    test('Without a key it asks for one', () async {
      final gateway = AurixGateway(
        loadKeys: () async => const AiKeys(),
        gemini: GeminiClient(_streaming(200, '')),
        prefs: prefs,
        groq: GroqClient(MockClient((_) async => http.Response('', 500))),
        offline: () => OfflineBrain(now: DateTime(2026, 12, 11, 9)),
      );
      expect(
        () => gateway.reply(_request).toList(),
        throwsA(isA<AiException>()
            .having((e) => e.kind, 'kind', AiErrorKind.noKey)),
      );
    });

    test('Gemini answers through the gateway', () async {
      final gateway = AurixGateway(
        loadKeys: () async => const AiKeys(gemini: 'AIzaKEY'),
        gemini: GeminiClient(_streaming(200, _sse([_chunk('Hi!')]))),
        prefs: prefs,
        groq: GroqClient(MockClient((_) async => http.Response('', 500))),
        offline: () => OfflineBrain(now: DateTime(2026, 12, 11, 9)),
      );
      final events = await gateway.reply(_request).toList();
      expect((events.first as AiStarted).engine, AiEngine.gemini);
      expect((events.last as AiText).delta, 'Hi!');
    });

    test('Free limit used up on one model: another Gemini model answers',
        () async {
      final asked = <String>[];
      final client = GeminiClient(
        MockClient.streaming((request, _) async {
          if (request.method == 'GET') {
            return http.StreamedResponse(
              Stream.value(utf8.encode(jsonEncode({
                'models': [
                  for (final m in [
                    'gemini-flash-latest',
                    'gemini-3.8-flash',
                    'gemini-2.5-flash',
                  ])
                    {
                      'name': 'models/$m',
                      'supportedGenerationMethods': ['generateContent'],
                    },
                ],
              }))),
              200,
            );
          }
          asked.add(request.url.pathSegments.last.split(':').first);
          if (!request.url.path.contains('gemini-2.5-flash')) {
            return http.StreamedResponse(
              Stream.value(utf8.encode('{"error":{"message":"quota"}}')),
              429,
            );
          }
          return http.StreamedResponse(
            Stream.value(utf8.encode(_sse([_chunk('From 2.5')]))),
            200,
          );
        }),
      );
      final gateway = AurixGateway(
        loadKeys: () async => const AiKeys(gemini: 'AQ.KEY'),
        gemini: client,
        prefs: prefs,
        groq: GroqClient(MockClient((_) async => http.Response('', 500))),
        offline: () => OfflineBrain(now: DateTime(2026, 12, 11, 9)),
      );
      final events = await gateway.reply(_request).toList();
      expect((events.first as AiStarted).engine, AiEngine.gemini);
      expect((events.last as AiText).delta, 'From 2.5');
      expect(asked,
          ['gemini-flash-latest', 'gemini-3.8-flash', 'gemini-2.5-flash']);
      expect(prefs.getString(geminiModelPrefKey), 'gemini-2.5-flash');
    });

    test('Thinking models get room for an answer', () {
      final body = GeminiClient.body(_request);
      final config = body['generationConfig'] as Map;
      expect(config['maxOutputTokens'], greaterThanOrEqualTo(8192));
    });

    test('A retired model is replaced by the best available one', () async {
      final calls = <String>[];
      final client = GeminiClient(
        MockClient.streaming((request, _) async {
          calls.add(request.url.path);
          if (request.method == 'GET') {
            return http.StreamedResponse(
              Stream.value(utf8.encode(jsonEncode({
                'models': [
                  {
                    'name': 'models/gemini-3.8-flash',
                    'supportedGenerationMethods': ['generateContent'],
                  },
                  {
                    'name': 'models/gemini-flash-latest',
                    'supportedGenerationMethods': ['generateContent'],
                  },
                ],
              }))),
              200,
            );
          }
          if (request.url.path.contains('gemini-flash-latest')) {
            return http.StreamedResponse(
              Stream.value(utf8.encode('{"error":{"code":404}}')),
              404,
            );
          }
          return http.StreamedResponse(
            Stream.value(utf8.encode(_sse([_chunk('From 3.8')]))),
            200,
          );
        }),
      );
      final gateway = AurixGateway(
        loadKeys: () async => const AiKeys(gemini: 'AIzaKEY'),
        gemini: client,
        prefs: prefs,
        groq: GroqClient(MockClient((_) async => http.Response('', 500))),
        offline: () => OfflineBrain(now: DateTime(2026, 12, 11, 9)),
      );
      final events = await gateway.reply(_request).toList();
      expect(events.whereType<AiText>().single.delta, 'From 3.8');
      expect(prefs.getString(geminiModelPrefKey), 'gemini-3.8-flash');
      expect(client.model, 'gemini-3.8-flash');
      expect(calls, hasLength(3));
    });
  });

  test('Key check lists models without using the answer limit', () async {
    final ok = await checkGeminiKey(
      GeminiClient(
        MockClient((request) async {
          expect(request.method, 'GET');
          return http.Response(
            jsonEncode({
              'models': [
                {
                  'name': 'models/gemini-flash-latest',
                  'supportedGenerationMethods': ['generateContent'],
                },
              ],
            }),
            200,
          );
        }),
      ),
      'AIzaKEY',
    );
    expect(ok.ok, isTrue);
    expect(ok.message, contains('gemini-flash-latest'));

    final bad = await checkGeminiKey(
      GeminiClient(
        MockClient(
          (_) async =>
              http.Response('{"error":{"message":"API key not valid"}}', 400),
        ),
      ),
      'nope',
    );
    expect(bad.ok, isFalse);
    expect(bad.message, contains('not valid'));
  });
}
