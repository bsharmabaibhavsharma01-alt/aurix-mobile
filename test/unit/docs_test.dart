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

  test('Reads Excel sheets and PowerPoint slides', () async {
    Uint8List zip(Map<String, String> files) {
      final a = Archive();
      files.forEach(
          (name, xml) => a.add(ArchiveFile.bytes(name, utf8.encode(xml))));
      return Uint8List.fromList(ZipEncoder().encodeBytes(a));
    }

    final xlsx = zip({
      'xl/workbook.xml':
          '<workbook><sheets><sheet name="Marks"/></sheets></workbook>',
      'xl/sharedStrings.xml':
          '<sst><si><t>Subject</t></si><si><t>Maths</t></si></sst>',
      'xl/worksheets/sheet1.xml': '<worksheet><sheetData>'
          '<row><c t="s"><v>0</v></c><c t="inlineStr"><is><t>Score</t></is></c></row>'
          '<row><c t="s"><v>1</v></c><c><v>92</v></c></row>'
          '</sheetData></worksheet>',
    });
    final sheet = await extractText('marks.xlsx', xlsx, pdf: pdf);
    expect(sheet.text, 'Sheet: Marks\nSubject\tScore\nMaths\t92');

    final pptx = zip({
      'ppt/slides/slide2.xml': '<p:sld xmlns:p="p" xmlns:a="a"><a:p><a:r>'
          '<a:t>Second</a:t></a:r></a:p></p:sld>',
      'ppt/slides/slide1.xml': '<p:sld xmlns:p="p" xmlns:a="a"><a:p><a:r>'
          '<a:t>Water </a:t></a:r><a:r><a:t>cycle</a:t></a:r></a:p></p:sld>',
    });
    final slides = await extractText('cycle.pptx', pptx, pdf: pdf);
    expect(slides.pages, 2);
    expect(slides.text, 'Slide 1\nWater cycle\n\nSlide 2\nSecond');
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

  test('Big files are read on a background thread with the same result',
      () async {
    final line = 'Photosynthesis makes food in green leaves.\n\n';
    final big = Uint8List.fromList(
        utf8.encode(line * (backgroundReadBytes ~/ line.length + 10)));
    expect(big.length, greaterThan(backgroundReadBytes));
    final doc = await extractText('notes.txt', big, pdf: FakePdfReader());
    expect(doc.text, startsWith('Photosynthesis'));
    expect(doc.text.length, lessThanOrEqualTo(maxDocChars));
    await expectLater(
      extractText('empty.txt',
          Uint8List.fromList(List.filled(backgroundReadBytes + 5, 32)),
          pdf: FakePdfReader()),
      throwsA(isA<DocReadException>()),
    );
  });

  test('Long text splits into paragraphs, remembered for the same text', () {
    const t = 'One\n\nTwo\n  \nThree';
    final p = paragraphs(t);
    expect(p, ['One', 'Two', 'Three']);
    expect(identical(paragraphs(t), p), isTrue);
    expect(paragraphs(''), ['']);
  });

  test('Relevant text still picks the matching parts quickly', () {
    final text = [
      for (var i = 0; i < 300; i++)
        i == 150 ? 'Mitochondria is the powerhouse of the cell. ' * 20
            : 'Filler paragraph number $i about other things. ' * 20,
    ].join('\n\n');
    final watch = Stopwatch()..start();
    final picked = relevantText(text, 'What is mitochondria?', maxChars: 3000);
    expect(watch.elapsedMilliseconds, lessThan(2000));
    expect(picked, contains('Mitochondria'));
    expect(picked.length, lessThanOrEqualTo(3200));
  });
}
