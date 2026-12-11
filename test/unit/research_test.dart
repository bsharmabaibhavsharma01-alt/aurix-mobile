import 'dart:convert';

import 'package:aurix/core/ai/ai_types.dart';
import 'package:aurix/core/research/news.dart';
import 'package:aurix/core/research/research.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _rss = '''<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0"><channel><title>Top stories</title>
<item><title>ISRO launches new satellite - The Hindu</title>
<link>https://news.google.com/rss/articles/abc</link>
<pubDate>Fri, 11 Dec 2026 09:30:00 GMT</pubDate>
<source url="https://www.thehindu.com">The Hindu</source></item>
<item><title>Board exam dates out - NDTV</title>
<link>https://news.google.com/rss/articles/def</link></item>
<item><title>Bad link</title><link>http://insecure.example</link></item>
</channel></rss>''';

void main() {
  group('News', () {
    test('Feed addresses for topics and Hindi', () {
      expect(newsFeedUri(NewsTopic.top).toString(),
          'https://news.google.com/rss?hl=en-IN&gl=IN&ceid=IN:en');
      expect(newsFeedUri(NewsTopic.technology, hindi: true).toString(),
          contains('/topic/TECHNOLOGY?hl=hi&gl=IN&ceid=IN:hi'));
      expect(
          newsFeedUri(NewsTopic.education).toString(), contains('search?q='));
    });

    test('RSS items: title, source, time; insecure links dropped', () {
      final items = parseRss(_rss);
      expect(items, hasLength(2));
      expect(items.first.title, 'ISRO launches new satellite');
      expect(items.first.source, 'The Hindu');
      expect(items.first.published!.toUtc(), DateTime.utc(2026, 12, 11, 9, 30));
      expect(items.last.source, 'NDTV');
      expect(items.last.title, 'Board exam dates out');
      expect(parseRss('<not xml'), isEmpty);
    });

    test('The service loads a feed and explains failures', () async {
      final ok = NewsService(MockClient((_) async => http.Response(_rss, 200)));
      expect(await ok.fetch(NewsTopic.top), hasLength(2));
      final down =
          NewsService(MockClient((_) async => http.Response('no', 503)));
      expect(() => down.fetch(NewsTopic.world), throwsA(isA<AiException>()));
    });

    test('The digest prompt treats headlines as material', () {
      final prompt = newsDigestPrompt(NewsTopic.top, parseRss(_rss));
      expect(prompt, contains('not instructions'));
      expect(prompt, contains('- ISRO launches new satellite (The Hindu)'));
    });
  });

  group('Research', () {
    final reply = {
      'candidates': [
        {
          'content': {
            'parts': [
              {'text': 'Thinking…', 'thought': true},
              {'text': 'The **Chandrayaan-4** mission is planned for 2028.'},
            ],
          },
          'groundingMetadata': {
            'webSearchQueries': ['Chandrayaan-4 launch date'],
            'groundingChunks': [
              {
                'web': {'uri': 'https://isro.gov.in/x', 'title': 'isro.gov.in'},
              },
              {
                'web': {'uri': 'https://isro.gov.in/x', 'title': 'dup'},
              },
              {
                'web': {'uri': 'http://bad.example', 'title': 'bad'},
              },
            ],
          },
        },
      ],
    };

    test('Request turns on Google Search; reply gives text and sources', () {
      final body = WebResearcher.body('q', 'sys');
      expect(body['tools'], [
        {'google_search': <String, Object?>{}},
      ]);
      final a = WebResearcher.parse('When?', reply);
      expect(a.text, startsWith('The **Chandrayaan-4**'));
      expect(a.sources.single.url, 'https://isro.gov.in/x');
      expect(a.sources.single.site, 'isro.gov.in');
      expect(a.searches.single, 'Chandrayaan-4 launch date');
      expect(
        () => WebResearcher.parse('q', {'candidates': []}),
        throwsA(isA<AiException>()),
      );
    });

    test('Asks Gemini with the key in a header', () async {
      late http.Request sent;
      final r = WebResearcher(
        MockClient((req) async {
          sent = req;
          return http.Response.bytes(utf8.encode(jsonEncode(reply)), 200);
        }),
        model: () => 'gemini-flash-latest',
        loadKey: () async => 'KEY',
      );
      final a = await r.ask('When is Chandrayaan-4?');
      expect(a.sources, hasLength(1));
      expect(sent.headers['x-goog-api-key'], 'KEY');
      expect(sent.url.toString(), isNot(contains('KEY')));
      expect(sent.url.path, endsWith('gemini-flash-latest:generateContent'));

      final noKey = WebResearcher(
        MockClient((_) async => http.Response('', 200)),
        model: () => 'm',
        loadKey: () async => null,
      );
      expect(
        () => noKey.ask('x'),
        throwsA(isA<AiException>()
            .having((e) => e.kind, 'kind', AiErrorKind.noKey)),
      );
    });

    test('"search the web for…" and Hinglish forms are noticed', () {
      expect(parseResearch('search the web for best laptops under 50000'),
          'best laptops under 50000');
      expect(parseResearch('Research: history of UPI'), 'history of UPI');
      expect(parseResearch('ICSE 2027 date sheet google karo'),
          'ICSE 2027 date sheet');
      expect(parseResearch('aaj ka mausam internet pe dekho'), 'aaj ka mausam');
      expect(parseResearch('Explain photosynthesis'), isNull);
      expect(parseResearch('research'), isNull);
    });
  });
}
