import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/docs/documents.dart';
import 'package:aurix/core/study/flashcards.dart';
import 'package:aurix/features/docs/doc_screen.dart';
import 'package:aurix/features/docs/docs_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/fake_ai.dart';
import '../support/fake_files.dart';

void main() {
  testWidgets('Add a file, get key points, ask, and delete', (tester) async {
    final store = InMemoryDocStore();
    final files = FakeFilePicker([
      textFile(
          'Soils.txt',
          'Alluvial soil is found in river plains.\n'
              'Black soil is good for cotton.'),
    ]);
    await pumpScreen(
      tester,
      const DocsScreen(),
      docs: store,
      files: files,
      extra: [
        aiGatewayProvider.overrideWithValue(
          ScriptedGateway('- **Black soil** suits cotton.'),
        ),
      ],
    );
    await settle(tester);
    expect(find.byKey(const Key('docs-empty')), findsOneWidget);

    await tester.tap(find.byKey(const Key('docs-add')));
    await settle(tester);
    expect(find.byType(DocScreen), findsOneWidget);
    expect(find.text('TXT · 13 words'), findsOneWidget);
    expect(store.docs.single.name, 'Soils.txt');

    await tester.tap(find.byKey(const Key('doc-points')));
    await settle(tester);
    expect(find.byKey(const Key('doc-answer')), findsOneWidget);
    expect(find.textContaining('suits cotton'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('doc-question')),
      'Which soil is good for cotton?',
    );
    await tester.tap(find.byKey(const Key('doc-ask')));
    await settle(tester);
    expect(find.text('Which soil is good for cotton?'), findsWidgets);

    await tester.tap(find.byKey(const Key('doc-text')));
    await settle(tester);
    expect(find.byKey(const Key('doc-full-text')), findsOneWidget);
    await tester.pageBack();
    await settle(tester);

    await tester.tap(find.byKey(const Key('doc-delete')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('gate-confirm')));
    await settle(tester);
    expect(store.docs, isEmpty);
    expect(find.byKey(const Key('docs-empty')), findsOneWidget);
  });

  testWidgets('Flashcards from a file make a new deck', (tester) async {
    final flashcards = InMemoryFlashcardStore();
    await pumpScreen(
      tester,
      const DocsScreen(),
      flashcards: flashcards,
      files: FakeFilePicker(
          [textFile('Cell.md', 'The nucleus controls the cell.')]),
      extra: [
        aiGatewayProvider.overrideWithValue(
          ScriptedGateway('[{"front":"What controls the cell?",'
              '"back":"The nucleus"}]'),
        ),
      ],
    );
    await settle(tester);
    await tester.tap(find.byKey(const Key('docs-add')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('doc-cards')));
    await settle(tester);
    expect(find.byKey(const Key('screen-deck')), findsOneWidget);
    expect(flashcards.deckList.single.name, 'Cell');
    expect(flashcards.cardList.single.back, 'The nucleus');
  });

  testWidgets('Unsupported files and blocked reading are explained',
      (tester) async {
    await pumpScreen(
      tester,
      const DocsScreen(),
      files:
          FakeFilePicker([textFile('photo.jpg', 'x'), textFile('a.txt', 'hi')]),
      prefs: const {
        'settings.onboarded': true,
        'safety.level.readFiles': 'blocked',
      },
    );
    await settle(tester);
    await tester.tap(find.byKey(const Key('docs-add')));
    await settle(tester);
    expect(find.textContaining('blocked'), findsOneWidget);
  });

  testWidgets('A file type AURIX cannot read', (tester) async {
    await pumpScreen(
      tester,
      const DocsScreen(),
      files: FakeFilePicker([textFile('photo.jpg', 'x')]),
    );
    await settle(tester);
    await tester.tap(find.byKey(const Key('docs-add')));
    await settle(tester);
    expect(find.textContaining('".jpg"'), findsOneWidget);
  });
}
