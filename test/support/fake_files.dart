import 'dart:convert';
import 'dart:typed_data';

import 'package:aurix/core/docs/doc_text.dart';

/// Returns the next file from [queue], or null (picker closed).
class FakeFilePicker implements FilePickerService {
  FakeFilePicker([List<PickedFile>? queue]) : queue = queue ?? [];

  final List<PickedFile> queue;

  @override
  Future<PickedFile?> pick() async => queue.isEmpty ? null : queue.removeAt(0);
}

/// Treats the PDF bytes as plain text, with one page per form feed.
class FakePdfReader implements PdfTextReader {
  @override
  Future<DocText> read(Uint8List bytes) async {
    final text = utf8.decode(bytes, allowMalformed: true);
    if (text.startsWith('LOCKED')) {
      throw const DocReadException('This PDF could not be opened.');
    }
    return DocText(text.replaceAll('\f', '\n'),
        pages: '\f'.allMatches(text).length + 1);
  }
}

PickedFile textFile(String name, String text) =>
    PickedFile(name, Uint8List.fromList(utf8.encode(text)));
