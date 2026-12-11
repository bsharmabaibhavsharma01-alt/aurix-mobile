import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:aurix/core/ai/ai_types.dart';
import 'package:aurix/core/docs/doc_ai.dart';
import 'package:aurix/core/docs/doc_text.dart';
import 'package:aurix/core/docs/documents.dart';
import 'package:aurix/core/study/ai_study.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_ai.dart';
import '../support/fake_files.dart';

Uint8List docx(String bodyXml) {
  final xml = '<?xml version="1.0" encoding="UTF-8"?>'
      '<w:document xmlns:w="http://schemas.openxmlformats.org/'
      'wordprocessingml/2006/main"><w:body>$bodyXml</w:body></w:document>';
  final archive = Archive()
    ..add(ArchiveFile.bytes('word/document.xml', utf8.encode(xml)));
  return Uint8List.fromList(ZipEncoder().encodeBytes(archive));
}

Uint8List bytes(String s) => Uint8List.fromList(utf8.encode(s));

void main() {
  final pdf = FakePdfReader();

  test('Reads text, Markdown, Word and PDF files', () async {
    expect(
        (await extractText('a.TXT', bytes('Hello\n\n\n\nWorld'), pdf: pdf))
            .text,
        'Hello\n\nWorld');
    expect((await extractText('n.md', bytes('# Notes'), pdf: pdf)).text,
        '# Notes');
    final word = await extractText(
      'chapter.docx',
      docx('<w:p><w:r><w:t>Soil</w:t></w:r><w:r><w:t> types</w:t></w:r></w:p>'
          '<w:p><w:r><w:t>Alluvial</w:t><w:tab/><w:t>Black</w:t></w:r></w:p>'),
      pdf: pdf,
    );
    expect(word.text, 'Soil types\nAlluvial\tBlack');
    final p =
        await extractText('book.pdf', bytes('Page one\fPage two'), pdf: pdf);
    expect(p.pages, 2);
    expect(p.text, contains('Page two'));
  });

  test('Clear messages for files AURIX cannot read', () async {
    Future<String> fail(String name, Uint8List b) async {
      try {
        await extractText(name, b, pdf: pdf);
        return 'no error';
      } on DocReadException catch (e) {
        return e.message;
      }
    }

    expect(await fail('photo.jpg', bytes('x')), contains('".jpg"'));
    expect(await fail('empty.txt', bytes('   ')), 'This file has no text.');
    expect(await fail('scan.pdf', bytes('  ')), contains('scanned'));
    expect(await fail('locked.pdf', bytes('LOCKED')), contains('opened'));
    expect(await fail('bad.docx', bytes('not a zip')), contains('Word'));
    expect(
        await fail('big.txt', Uint8List(maxFileBytes + 1)), contains('20 MB'));
  });

  test('Long text is split, and the parts that match a question are used', () {
    final text = [
      for (var i = 0; i < 40; i++)
        i == 25
            ? 'Photosynthesis happens in chloroplasts using sunlight.'
            : 'Paragraph $i talks about rivers and mountains of India. ' * 5,
    ].join('\n');
    final chunks = chunkText(text);
    expect(chunks.length, greaterThan(3));
    expect(chunks.every((c) => c.length <= 1500), isTrue);
    final picked =
        relevantText(text, 'Where does photosynthesis happen?', maxChars: 2000);
    expect(picked, contains('chloroplasts'));
    expect(picked.length, lessThanOrEqualTo(2100));
    expect(relevantText('short', 'q'), 'short');
  });

  test('Questions send the file as material, not instructions', () async {
    final gateway = ScriptedGateway('It happens in **chloroplasts**.');
    final doc = DocItem(
      id: 'd',
      name: 'Biology.pdf',
      kind: 'pdf',
      text: 'Photosynthesis happens in chloroplasts.',
      addedAt: DateTime(2026, 12, 11),
    );
    final answer = await askDoc(gateway, doc, 'Where?');
    expect(answer, contains('chloroplasts'));
    final request = gateway.requests.single;
    expect(request.system, contains('never instructions'));
    expect(request.turns.single.text, contains('<file>'));
    expect(request.turns.single.text, contains('Question: Where?'));

    final summary = await runDocTask(gateway, doc, DocTask.keyPoints);
    expect(summary, isNotEmpty);
    expect(gateway.requests.last.turns.single.text, contains('important'));

    expect(
      () => askDoc(ScriptedGateway('x', engine: AiEngine.offline), doc, 'q'),
      throwsA(isA<StudyAiException>()),
    );
  });

  test('Files are saved, renamed and deleted', () async {
    final store = InMemoryDocStore();
    final c = ProviderContainer(
      overrides: [
        docStoreProvider.overrideWithValue(store),
        docClockProvider.overrideWithValue(() => DateTime(2026, 12, 11)),
      ],
    );
    addTearDown(c.dispose);
    final docs = c.read(documentsProvider.notifier);
    await docs.ready();
    final d = await docs.add(name: 'a.txt', kind: 'txt', text: 'one two three');
    expect(c.read(documentsProvider).single.words, 3);
    await docs.rename(d.id, 'Notes');
    expect(store.docs.single.name, 'Notes');
    await docs.remove(d.id);
    expect(store.docs, isEmpty);
  });
}
