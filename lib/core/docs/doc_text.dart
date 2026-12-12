import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:xml/xml.dart';

/// Kinds of files AURIX can read.
const readableKinds = [
  'pdf',
  'docx',
  'xlsx',
  'pptx',
  'txt',
  'md',
  'csv',
  'json',
];

/// Largest file AURIX reads, in bytes (20 MB).
const maxFileBytes = 20 * 1024 * 1024;

/// Most text kept from one file, in characters.
const maxDocChars = 400000;

class DocReadException implements Exception {
  const DocReadException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Text taken out of a file.
class DocText {
  const DocText(this.text, {this.pages = 0});
  final String text;
  final int pages;
}

/// Reads the text of a PDF. The phone uses PDFium; tests use a fake.
abstract interface class PdfTextReader {
  Future<DocText> read(Uint8List bytes);
}

class DevicePdfTextReader implements PdfTextReader {
  bool _ready = false;

  @override
  Future<DocText> read(Uint8List bytes) async {
    if (!_ready) {
      await pdfrxFlutterInitialize();
      _ready = true;
    }
    final PdfDocument doc;
    try {
      doc = await PdfDocument.openData(bytes);
    } catch (_) {
      throw const DocReadException(
        'This PDF could not be opened. It may be locked with a password.',
      );
    }
    try {
      final out = StringBuffer();
      for (final page in doc.pages) {
        final text = await page.loadText();
        if (text != null) out.writeln(text.fullText.trim());
        out.writeln();
        if (out.length > maxDocChars) break;
      }
      return DocText(out.toString(), pages: doc.pages.length);
    } finally {
      await doc.dispose();
    }
  }
}

final pdfTextReaderProvider =
    Provider<PdfTextReader>((ref) => DevicePdfTextReader());

/// The lower-case extension of a file name ("Notes.PDF" → "pdf").
String kindOf(String name) {
  final dot = name.lastIndexOf('.');
  return dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
}

/// Takes the readable text out of a file's bytes.
Future<DocText> extractText(
  String name,
  Uint8List bytes, {
  required PdfTextReader pdf,
}) async {
  if (bytes.length > maxFileBytes) {
    throw const DocReadException('This file is bigger than 20 MB.');
  }
  final kind = kindOf(name);
  if (kind == 'pdf') return _finish(kind, await pdf.read(bytes));
  if (!_plainKinds.contains(kind)) {
    throw DocReadException(
      'AURIX can read PDF, Word, Excel, PowerPoint and text files. '
      '"${kind.isEmpty ? name : '.$kind'}" files are not supported yet.',
    );
  }
  // Big files are opened on a background thread so the screen keeps
  // moving on slower phones (Days 191–200).
  final job = (kind, bytes);
  return bytes.length > backgroundReadBytes
      ? compute(_readPlain, job)
      : _readPlain(job);
}

/// Files bigger than this are read on a background thread.
const backgroundReadBytes = 512 * 1024;

const _plainKinds = {'txt', 'md', 'csv', 'json', 'docx', 'xlsx', 'pptx'};

DocText _readPlain((String, Uint8List) job) {
  final (kind, bytes) = job;
  final DocText result;
  switch (kind) {
    case 'docx':
      result = DocText(docxText(bytes));
    case 'xlsx':
      result = DocText(xlsxText(bytes));
    case 'pptx':
      final slides = pptxSlides(bytes);
      result = DocText(
        [
          for (final (i, t) in slides.indexed) 'Slide ${i + 1}\n$t',
        ].join('\n\n'),
        pages: slides.length,
      );
    default:
      result = DocText(utf8.decode(bytes, allowMalformed: true));
  }
  return _finish(kind, result);
}

DocText _finish(String kind, DocText result) {
  final clean = tidyText(result.text);
  if (clean.trim().isEmpty) {
    throw DocReadException(
      kind == 'pdf'
          ? 'No text found. This PDF may be a scanned image, which AURIX '
              'cannot read yet.'
          : 'This file has no text.',
    );
  }
  return DocText(
    clean.length > maxDocChars ? clean.substring(0, maxDocChars) : clean,
    pages: result.pages,
  );
}

Archive _openZip(Uint8List bytes, String what) {
  try {
    return ZipDecoder().decodeBytes(bytes);
  } catch (_) {
    throw DocReadException('This $what file could not be opened.');
  }
}

String _entry(ArchiveFile f) => utf8.decode(f.content as List<int>);

/// Text of an Excel .xlsx file: each sheet as rows of cells, tab-separated.
String xlsxText(Uint8List bytes) {
  final zip = _openZip(bytes, 'Excel');
  final shared = <String>[];
  final sst = zip.findFile('xl/sharedStrings.xml');
  if (sst != null) {
    for (final si in XmlDocument.parse(_entry(sst)).findAllElements('si')) {
      shared.add(si.findAllElements('t').map((t) => t.innerText).join());
    }
  }
  final names = <String>[];
  final book = zip.findFile('xl/workbook.xml');
  if (book != null) {
    for (final s in XmlDocument.parse(_entry(book)).findAllElements('sheet')) {
      names.add(s.getAttribute('name') ?? 'Sheet ${names.length + 1}');
    }
  }
  final sheets = zip.files
      .where((f) => RegExp(r'^xl/worksheets/sheet\d+\.xml$').hasMatch(f.name))
      .toList()
    ..sort((a, b) {
      int n(String s) =>
          int.parse(RegExp(r'(\d+)\.xml$').firstMatch(s)!.group(1)!);
      return n(a.name).compareTo(n(b.name));
    });
  final out = StringBuffer();
  for (final (i, sheet) in sheets.indexed) {
    out.writeln('Sheet: ${i < names.length ? names[i] : 'Sheet ${i + 1}'}');
    final xml = XmlDocument.parse(_entry(sheet));
    for (final row in xml.findAllElements('row')) {
      final cells = <String>[];
      for (final c in row.findElements('c')) {
        final type = c.getAttribute('t');
        String value;
        if (type == 'inlineStr') {
          value = c.findAllElements('t').map((t) => t.innerText).join();
        } else {
          final v = c.getElement('v')?.innerText ?? '';
          value = type == 's'
              ? (int.tryParse(v) != null && int.parse(v) < shared.length
                  ? shared[int.parse(v)]
                  : '')
              : v;
        }
        cells.add(value);
      }
      while (cells.isNotEmpty && cells.last.isEmpty) {
        cells.removeLast();
      }
      if (cells.isNotEmpty) out.writeln(cells.join('\t'));
      if (out.length > maxDocChars) break;
    }
    out.writeln();
  }
  return out.toString();
}

/// Text of each PowerPoint .pptx slide, in order.
List<String> pptxSlides(Uint8List bytes) {
  final zip = _openZip(bytes, 'PowerPoint');
  final slides = zip.files
      .where((f) => RegExp(r'^ppt/slides/slide\d+\.xml$').hasMatch(f.name))
      .toList()
    ..sort((a, b) {
      int n(String s) =>
          int.parse(RegExp(r'(\d+)\.xml$').firstMatch(s)!.group(1)!);
      return n(a.name).compareTo(n(b.name));
    });
  return [
    for (final slide in slides)
      XmlDocument.parse(_entry(slide))
          .findAllElements('a:p')
          .map((p) => p.findAllElements('a:t').map((t) => t.innerText).join())
          .where((line) => line.trim().isNotEmpty)
          .join('\n'),
  ];
}

/// Text of a Word .docx file: one line per paragraph.
String docxText(Uint8List bytes) {
  final zip = _openZip(bytes, 'Word');
  final entry = zip.findFile('word/document.xml');
  if (entry == null) {
    throw const DocReadException('This Word file has no text part.');
  }
  final xml = XmlDocument.parse(_entry(entry));
  final out = StringBuffer();
  for (final p in xml.findAllElements('w:p')) {
    final line = StringBuffer();
    for (final node in p.descendants.whereType<XmlElement>()) {
      switch (node.name.qualified) {
        case 'w:t':
          line.write(node.innerText);
        case 'w:tab':
          line.write('\t');
        case 'w:br':
          line.write('\n');
      }
    }
    out.writeln(line.toString());
  }
  return out.toString();
}

/// Removes extra blank lines and spaces.
String tidyText(String text) => text
    .replaceAll('\r\n', '\n')
    // Line by line: a pattern here took minutes on a file of only spaces.
    .split('\n')
    .map((l) => l.trimRight())
    .join('\n')
    .replaceAll(RegExp(r'\n{3,}'), '\n\n')
    .trim();

/// Splits text into overlapping pieces for questions.
List<String> chunkText(String text, {int size = 1500, int overlap = 200}) {
  if (text.length <= size) return [text];
  final chunks = <String>[];
  var start = 0;
  while (start < text.length) {
    var end = (start + size).clamp(0, text.length);
    if (end < text.length) {
      final para = text.lastIndexOf('\n', end);
      if (para > start + size ~/ 2) end = para;
    }
    chunks.add(text.substring(start, end).trim());
    if (end >= text.length) break;
    start = end - overlap;
  }
  return chunks;
}

const _skip = {
  'the',
  'a',
  'an',
  'is',
  'are',
  'was',
  'what',
  'which',
  'who',
  'how',
  'why',
  'of',
  'in',
  'on',
  'to',
  'and',
  'or',
  'for',
  'this',
  'that',
  'it',
  'do',
  'does',
  'kya',
  'hai',
  'ka',
  'ki',
  'ke',
  'me',
  'mein',
  'about',
};

/// The pieces of [text] most related to [question], up to [maxChars],
/// in their order in the file.
String relevantText(String text, String question, {int maxChars = 9000}) {
  if (text.length <= maxChars) return text;
  final chunks = chunkText(text);
  final words = question
      .toLowerCase()
      .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))
      .where((w) => w.length > 1 && !_skip.contains(w))
      .toSet();
  final scored = <(int, double)>[];
  for (var i = 0; i < chunks.length; i++) {
    final lower = chunks[i].toLowerCase();
    var score = 0.0;
    for (final w in words) {
      // Counts matches without building a pattern for every piece.
      for (var at = lower.indexOf(w); at >= 0; at = lower.indexOf(w, at + 1)) {
        score++;
      }
    }
    // A small push for the start of the file, which often says what it is.
    if (i == 0) score += 0.5;
    scored.add((i, score));
  }
  scored.sort((a, b) => b.$2.compareTo(a.$2));
  final picked = <int>[];
  var used = 0;
  for (final (i, _) in scored) {
    if (used + chunks[i].length > maxChars) continue;
    picked.add(i);
    used += chunks[i].length;
  }
  picked.sort();
  return picked.map((i) => chunks[i]).join('\n…\n');
}

/// A file the user picked.
class PickedFile {
  const PickedFile(this.name, this.bytes);
  final String name;
  final Uint8List bytes;
}

/// Opens the phone's file picker. Tests use a fake.
abstract interface class FilePickerService {
  Future<PickedFile?> pick();
}

class DeviceFilePicker implements FilePickerService {
  @override
  Future<PickedFile?> pick() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: readableKinds,
    );
    if (file == null) return null;
    final size = await file.length();
    if (size != null && size > maxFileBytes) {
      throw const DocReadException('This file is bigger than 20 MB.');
    }
    return PickedFile(file.name, await file.readAsBytes());
  }
}

final filePickerProvider =
    Provider<FilePickerService>((ref) => DeviceFilePicker());

String? _lastText;
List<String> _lastParagraphs = const [];

/// The text split at blank lines, for showing a long file piece by piece.
/// The last answer is remembered, so a list can ask for it on every row.
List<String> paragraphs(String text) {
  if (identical(text, _lastText)) return _lastParagraphs;
  final parts =
      text.split(RegExp(r'\n\s*\n')).where((p) => p.trim().isNotEmpty).toList();
  _lastText = text;
  _lastParagraphs = parts.isEmpty ? const [''] : parts;
  return _lastParagraphs;
}
