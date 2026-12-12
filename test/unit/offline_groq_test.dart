import 'dart:convert';

import 'package:aurix/core/ai/ai_keys.dart';
import 'package:aurix/core/ai/ai_types.dart';
import 'package:aurix/core/ai/aurix_gateway.dart';
import 'package:aurix/core/ai/calculator.dart';
import 'package:aurix/core/ai/gemini_client.dart';
import 'package:aurix/core/ai/groq_client.dart';
import 'package:aurix/core/ai/offline_brain.dart';
import 'package:aurix/core/settings/app_language.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

AiRequest _ask(String q) =>
    AiRequest(system: 'You are AURIX.', turns: [AiTurn(AiRole.user, q)]);

http.StreamedResponse _res(int status, String body) =>
    http.StreamedResponse(Stream.value(utf8.encode(body)), status);

String _geminiSse(String text) => 'data: ${jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {'text': text},
                ],
              },
            },
          ],
        })}\n\n';

String _groqSse(List<String> pieces) => [
      for (final p in pieces)
        'data: ${jsonEncode({
              'choices': [
                {
                  'delta': {'content': p},
                },
              ],
            })}\n\n',
      'data: [DONE]\n\n',
    ].join();

void main() {
  group('Calculator', () {
    test('Sums, brackets, powers and percent', () {
      expect(calculate('2+3*4'), 14);
      expect(calculate('(2+3)*4'), 20);
      expect(calculate('what is 2^10?'), 1024);
      expect(calculate('15% of 200'), 30);
      expect(calculate('12 x 12'), 144);
      expect(calculate('100 / 8 ='), 12.5);
      expect(calculate('-5 + 2'), -3);
      expect(calculate('25*4 kitna hai'), 100);
      expect(calculate('1,000 + 500'), 1500);
    });

    test('Not sums, or impossible sums, give null', () {
      expect(calculate('hello'), isNull);
      expect(calculate('42'), isNull);
      expect(calculate('5/0'), isNull);
      expect(calculate('2+'), isNull);
      expect(calculate('Plan my day'), isNull);
    });

    test('Numbers print without long tails', () {
      expect(formatNumber(12), '12');
      expect(formatNumber(12.5), '12.5');
      expect(formatNumber(10 / 3), '3.333333');
    });
  });

  group('Offline brain', () {
    final brain = OfflineBrain(
      now: DateTime(2026, 12, 11, 21, 5),
      name: 'Baibhav',
    );

    test('Time, date, sums, greetings and thanks', () {
      expect(brain.answer('what time is it'), contains('9:05 PM'));
      expect(brain.answer("what's the date"),
          contains('Friday, 11 December 2026'));
      expect(brain.answer('25 * 4'), contains('**100**'));
      expect(brain.answer('hello'), startsWith('Good night, Baibhav!'));
      expect(brain.answer('thanks'), contains('welcome'));
      expect(brain.answer('who are you'), contains('AURIX'));
    });

    test('Hindi and Hinglish answers', () {
      final hindi = OfflineBrain(
        now: DateTime(2026, 12, 11, 9, 30),
        language: AppLanguage.hindi,
      );
      expect(hindi.answer('kitne baje hain'), 'अभी **9:30 AM** बजे हैं।');
      final hinglish = OfflineBrain(
        now: DateTime(2026, 12, 11, 9, 30),
        language: AppLanguage.hinglish,
      );
      expect(hinglish.answer('2+2'), 'Answer hai **4**.');
    });

    test('Long questions and unknown ones are left to the real AI', () {
      expect(brain.answer('Give me a time table for my study week please'),
          isNull);
      expect(brain.answer('Explain GST'), isNull);
      expect(brain.answer(''), isNull);
    });
  });

  group('Groq', () {
    test('Request uses the OpenAI format with a Bearer key', () async {
      late http.Request sent;
      final client = GroqClient(
        MockClient.streaming((request, _) async {
          sent = request as http.Request;
          return _res(200, _groqSse(['Hello ', 'there']));
        }),
      );
      final pieces = await client.stream(_ask('Hi'), 'gsk_KEY').toList();
      expect(pieces, ['Hello ', 'there']);
      expect(sent.headers['authorization'], 'Bearer gsk_KEY');
      final body = jsonDecode(sent.body) as Map<String, Object?>;
      expect(body['stream'], isTrue);
      expect(body['model'], GroqClient.defaultModel);
      expect((body['messages'] as List).first, {
        'role': 'system',
        'content': 'You are AURIX.',
      });
    });

    test('Wrong key and retired model are recognised', () async {
      Future<AiException> fail(int status, String body) async {
        try {
          await GroqClient(
                  MockClient.streaming((_, __) async => _res(status, body)))
              .stream(_ask('Hi'), 'k')
              .toList();
        } on AiException catch (e) {
          return e;
        }
        throw StateError('no error');
      }

      expect((await fail(401, '{"error":{"message":"Invalid API Key"}}')).kind,
          AiErrorKind.badKey);
      expect(
        (await fail(400, '{"error":{"code":"model_decommissioned"}}'))
            .statusCode,
        404,
      );
    });

    test('Model list skips speech models and puts preferred first', () async {
      final client = GroqClient(
        MockClient(
          (_) async => http.Response(
            jsonEncode({
              'data': [
                {'id': 'whisper-large-v3'},
                {'id': 'llama-3.1-8b-instant'},
                {'id': 'openai/gpt-oss-120b'},
                {'id': 'some-new-model'},
              ],
            }),
            200,
          ),
        ),
      );
      expect(await client.chatModels('k'), [
        'openai/gpt-oss-120b',
        'llama-3.1-8b-instant',
        'some-new-model',
      ]);
    });
  });

  group('Gateway fallback', () {
    late SharedPreferences prefs;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
    });

    AurixGateway gateway({
      required AiKeys keys,
      required MockClient geminiHttp,
      MockClient? groqHttp,
    }) =>
        AurixGateway(
          loadKeys: () async => keys,
          gemini: GeminiClient(geminiHttp),
          groq: GroqClient(
            groqHttp ?? MockClient((_) async => http.Response('', 500)),
          ),
          prefs: prefs,
          offline: () => OfflineBrain(now: DateTime(2026, 12, 11, 9)),
        );

    test('Gemini busy: Groq answers and the user is told', () async {
      final g = gateway(
        keys: const AiKeys(gemini: 'AIza', groq: 'gsk_'),
        geminiHttp: MockClient.streaming((_, __) async => _res(429, '{}')),
        groqHttp: MockClient.streaming(
          (_, __) async => _res(200, _groqSse(['Groq ', 'here'])),
        ),
      );
      final events = await g.reply(_ask('Explain GST')).toList();
      expect((events.first as AiStarted).engine, AiEngine.groq);
      expect(events.whereType<AiNotice>().single.message,
          startsWith('Gemini could not answer, so Groq did. Gemini: '));
      expect(events.whereType<AiNotice>().single.message, contains('limit'));
      expect(
          events.whereType<AiText>().map((e) => e.delta).join(), 'Groq here');
    });

    test('Gemini fine: Groq is never called', () async {
      var groqCalls = 0;
      final g = gateway(
        keys: const AiKeys(gemini: 'AIza', groq: 'gsk_'),
        geminiHttp: MockClient.streaming(
          (_, __) async => _res(200, _geminiSse('Gemini answer')),
        ),
        groqHttp: MockClient.streaming((_, __) async {
          groqCalls++;
          return _res(200, '');
        }),
      );
      final events = await g.reply(_ask('Hi')).toList();
      expect((events.first as AiStarted).engine, AiEngine.gemini);
      expect(groqCalls, 0);
    });

    test('No internet: simple questions still get an offline answer', () async {
      final g = gateway(
        keys: const AiKeys(gemini: 'AIza'),
        geminiHttp: MockClient.streaming(
          (_, __) async => throw http.ClientException('offline'),
        ),
      );
      final events = await g.reply(_ask('12*12')).toList();
      expect((events.first as AiStarted).engine, AiEngine.offline);
      expect(
          events.whereType<AiNotice>().single.message, contains('No internet'));
      expect(events.whereType<AiText>().single.delta, contains('144'));
    });

    test('No internet and a hard question: the real error is shown', () async {
      final g = gateway(
        keys: const AiKeys(gemini: 'AIza'),
        geminiHttp: MockClient.streaming(
          (_, __) async => throw http.ClientException('offline'),
        ),
      );
      expect(
        () => g.reply(_ask('Explain GST')).toList(),
        throwsA(isA<AiException>()
            .having((e) => e.kind, 'kind', AiErrorKind.network)),
      );
    });

    test('No keys: offline answers time, otherwise asks for a key', () async {
      final g = gateway(
        keys: const AiKeys(),
        geminiHttp: MockClient((_) async => http.Response('', 500)),
      );
      final events = await g.reply(_ask('time?')).toList();
      expect((events.first as AiStarted).engine, AiEngine.offline);
      expect(
        () => g.reply(_ask('Explain GST')).toList(),
        throwsA(isA<AiException>()
            .having((e) => e.kind, 'kind', AiErrorKind.noKey)),
      );
    });

    test('A safety block is not sent to the backup', () async {
      var groqCalls = 0;
      final g = gateway(
        keys: const AiKeys(gemini: 'AIza', groq: 'gsk_'),
        geminiHttp: MockClient.streaming(
          (_, __) async => _res(
            200,
            'data: {"promptFeedback":{"blockReason":"SAFETY"}}\n\n',
          ),
        ),
        groqHttp: MockClient.streaming((_, __) async {
          groqCalls++;
          return _res(200, _groqSse(['x']));
        }),
      );
      await expectLater(
        g.reply(_ask('something')).toList(),
        throwsA(isA<AiException>()
            .having((e) => e.kind, 'kind', AiErrorKind.blocked)),
      );
      expect(groqCalls, 0);
    });
  });

  test('A retired Groq model is swapped and remembered', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final groq = GroqClient(
      MockClient.streaming((request, _) async {
        if (request.method == 'GET') {
          return _res(
              200,
              jsonEncode({
                'data': [
                  {'id': 'llama-3.3-70b-versatile'},
                  {'id': 'openai/gpt-oss-120b'},
                ],
              }));
        }
        final body = jsonDecode((request as http.Request).body) as Map;
        if (body['model'] == 'llama-3.3-70b-versatile') {
          return _res(400, '{"error":{"code":"model_decommissioned"}}');
        }
        return _res(200, _groqSse(['new model']));
      }),
    );
    final g = AurixGateway(
      loadKeys: () async => const AiKeys(groq: 'gsk_'),
      gemini: GeminiClient(MockClient((_) async => http.Response('', 500))),
      groq: groq,
      prefs: prefs,
      offline: () => OfflineBrain(now: DateTime(2026, 12, 11)),
    );
    final events = await g.reply(_ask('Hi')).toList();
    expect(events.whereType<AiText>().single.delta, 'new model');
    expect(prefs.getString(groqModelPrefKey), 'openai/gpt-oss-120b');
  });
}
