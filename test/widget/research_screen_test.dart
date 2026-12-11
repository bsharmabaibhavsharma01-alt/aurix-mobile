import 'dart:convert';

import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/research/links.dart';
import 'package:aurix/core/research/news.dart';
import 'package:aurix/core/research/research.dart';
import 'package:aurix/features/chat/chat_controller.dart';
import 'package:aurix/features/chat/chat_screen.dart';
import 'package:aurix/features/research/research_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../support/app_harness.dart';
import '../support/fake_ai.dart';

class FakeLinks implements LinkOpener {
  final List<Uri> opened = [];

  @override
  Future<bool> open(Uri url) async {
    opened.add(url);
    return true;
  }
}

WebResearcher researcher({String? key = 'KEY'}) => WebResearcher(
      MockClient(
        (_) async => http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {'text': 'The **ICSE** exams start in February.'},
                    ],
                  },
                  'groundingMetadata': {
                    'groundingChunks': [
                      {
                        'web': {
                          'uri': 'https://cisce.org/dates',
                          'title': 'cisce.org',
                        },
                      },
                    ],
                  },
                },
              ],
            }),
          ),
          200,
        ),
      ),
      model: () => 'gemini-flash-latest',
      loadKey: () async => key,
    );

const _rss = '<rss><channel>'
    '<item><title>Rain in Delhi - NDTV</title>'
    '<link>https://news.google.com/a</link></item>'
    '<item><title>New metro line - The Hindu</title>'
    '<link>https://news.google.com/b</link></item>'
    '</channel></rss>';

void main() {
  testWidgets('Research answers with sources; opening one asks first',
      (tester) async {
    final links = FakeLinks();
    await pumpScreen(
      tester,
      const ResearchScreen(),
      extra: [
        webResearcherProvider.overrideWithValue(researcher()),
        linkOpenerProvider.overrideWithValue(links),
      ],
    );
    await settle(tester);
    await tester.enterText(
      find.byKey(const Key('research-question')),
      'When do ICSE exams start?',
    );
    await tester.tap(find.byKey(const Key('research-go')));
    await settle(tester);
    expect(find.byKey(const Key('research-answer')), findsOneWidget);
    expect(find.text('cisce.org'), findsWidgets);

    await tester.tap(find.byKey(const Key('research-source-0')));
    await settle(tester);
    expect(find.byKey(const Key('gate-confirm')), findsOneWidget);
    await tester.tap(find.byKey(const Key('gate-confirm')));
    await settle(tester);
    expect(links.opened.single.toString(), 'https://cisce.org/dates');
  });

  testWidgets('Research without a Gemini key explains it', (tester) async {
    await pumpScreen(
      tester,
      const ResearchScreen(),
      extra: [webResearcherProvider.overrideWithValue(researcher(key: null))],
    );
    await settle(tester);
    await tester.enterText(find.byKey(const Key('research-question')), 'x y z');
    await tester.tap(find.byKey(const Key('research-go')));
    await settle(tester);
    expect(find.textContaining('free Gemini key'), findsOneWidget);
  });

  testWidgets('News: headlines, topics, digest, errors', (tester) async {
    var fail = false;
    await pumpScreen(
      tester,
      const ResearchScreen(startOnNews: true),
      extra: [
        newsServiceProvider.overrideWithValue(
          NewsService(
            MockClient(
              (_) async =>
                  fail ? http.Response('down', 500) : http.Response(_rss, 200),
            ),
          ),
        ),
        aiGatewayProvider
            .overrideWithValue(ScriptedGateway('- Rain and a new metro.')),
      ],
    );
    await settle(tester);
    expect(find.text('Rain in Delhi'), findsOneWidget);
    expect(find.text('NDTV'), findsOneWidget);
    await tester.tap(find.byKey(const Key('news-digest')));
    await settle(tester);
    expect(find.byKey(const Key('news-digest-text')), findsOneWidget);

    fail = true;
    await tester.tap(find.byKey(const Key('news-topic-world')));
    await settle(tester);
    expect(find.byKey(const Key('news-error')), findsOneWidget);
  });

  testWidgets('"search the web for…" in Chat answers with sources',
      (tester) async {
    await pumpScreen(
      tester,
      const ChatScreen(),
      extra: [webResearcherProvider.overrideWithValue(researcher())],
    );
    await tester.enterText(
      find.byKey(const Key('chat-input')),
      'search the web for ICSE exam dates',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('chat-send')));
    await settle(tester);
    final chat = ProviderScope.containerOf(
      tester.element(find.byType(ChatScreen)),
    ).read(chatProvider);
    expect(chat.messages.last.text, contains('Sources: cisce.org'));
  });
}
