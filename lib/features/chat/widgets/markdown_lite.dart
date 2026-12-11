import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme/aurix_colors.dart';
import '../../../app/theme/aurix_theme.dart';
import '../../../core/design/aurix_tokens.dart';

/// A small Markdown renderer for AI answers: headings (#), bullet and
/// numbered lists, quotes (>), code blocks (```), and **bold**, *italic*
/// and `code` inside lines. Unknown syntax shows as plain text.
class MarkdownLite extends StatelessWidget {
  const MarkdownLite(this.text, {super.key, this.style, this.trailing});

  final String text;
  final TextStyle? style;

  /// Added after the last line (the blinking cursor while streaming).
  final InlineSpan? trailing;

  @override
  Widget build(BuildContext context) {
    final base = style ?? Theme.of(context).textTheme.bodyLarge!;
    final blocks = parseBlocks(text);
    final children = <Widget>[];
    for (var i = 0; i < blocks.length; i++) {
      final block = blocks[i];
      final isLast = i == blocks.length - 1;
      final tail = isLast ? trailing : null;
      if (i > 0) {
        children.add(SizedBox(height: block.kind == BlockKind.item ? 4 : 8));
      }
      children.add(_buildBlock(context, block, base, tail));
    }
    if (children.isEmpty && trailing != null) {
      children.add(Text.rich(TextSpan(children: [trailing!]), style: base));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }

  Widget _buildBlock(
    BuildContext context,
    MdBlock block,
    TextStyle base,
    InlineSpan? tail,
  ) {
    Text rich(String line, TextStyle s) => Text.rich(
          TextSpan(children: [...inlineSpans(line, s), if (tail != null) tail]),
          style: s,
        );

    switch (block.kind) {
      case BlockKind.heading:
        final size = switch (block.level) { 1 => 20.0, 2 => 18.0, _ => 16.0 };
        return rich(
          block.text,
          base.copyWith(fontSize: size, fontWeight: FontWeight.w700),
        );
      case BlockKind.item:
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: block.marker.length > 2 ? 28 : 18,
              child: Text(
                block.marker,
                style: base.copyWith(
                  color: AurixColors.cyan,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Expanded(child: rich(block.text, base)),
          ],
        );
      case BlockKind.quote:
        return Container(
          padding: const EdgeInsets.only(left: 10),
          decoration: const BoxDecoration(
            border: Border(
              left: BorderSide(color: AurixColors.purple, width: 3),
            ),
          ),
          child: rich(
            block.text,
            base.copyWith(color: AurixColors.textSecondary),
          ),
        );
      case BlockKind.code:
        return _CodeBlock(code: block.text, tail: tail, base: base);
      case BlockKind.paragraph:
        return rich(block.text, base);
    }
  }
}

class _CodeBlock extends StatelessWidget {
  const _CodeBlock({required this.code, required this.base, this.tail});

  final String code;
  final TextStyle base;
  final InlineSpan? tail;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AurixColors.background,
        borderRadius: BorderRadius.circular(AurixRadius.sm),
        border: Border.all(color: AurixColors.outline),
      ),
      child: Stack(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 12, 40, 12),
            child: Text.rich(
              TextSpan(
                  children: [TextSpan(text: code), if (tail != null) tail!]),
              style: base.copyWith(
                fontFamily: AurixTheme.monoFont,
                fontSize: 13,
                height: 1.4,
                color: AurixColors.cyan,
              ),
            ),
          ),
          Positioned(
            right: 0,
            top: 0,
            child: IconButton(
              tooltip: 'Copy code',
              visualDensity: VisualDensity.compact,
              icon: const Icon(
                Icons.copy_rounded,
                size: 16,
                color: AurixColors.textSecondary,
              ),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: code));
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(const SnackBar(content: Text('Code copied')));
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// The answer as plain text, without Markdown signs (for copying).
String plainText(String markdown) {
  final out = <String>[];
  for (final b in parseBlocks(markdown)) {
    final text = b.text
        .replaceAllMapped(RegExp(r'\*\*(.+?)\*\*'), (m) => m[1]!)
        .replaceAllMapped(RegExp(r'`([^`]+)`'), (m) => m[1]!)
        .replaceAllMapped(RegExp(r'(?<![\w*])\*([^*\s][^*]*?)\*'), (m) => m[1]!)
        .replaceAllMapped(RegExp(r'(?<!\w)_([^_\s][^_]*?)_'), (m) => m[1]!);
    out.add(switch (b.kind) {
      BlockKind.item => '${b.marker} $text',
      _ => text,
    });
  }
  return out.join('\n');
}

enum BlockKind { paragraph, heading, item, quote, code }

/// One block of the parsed answer.
class MdBlock {
  const MdBlock(this.kind, this.text, {this.level = 0, this.marker = ''});

  final BlockKind kind;
  final String text;

  /// Heading level (1–3).
  final int level;

  /// List marker to show: "•" or "1.".
  final String marker;

  @override
  String toString() => '$kind($marker$level: $text)';
}

final RegExp _heading = RegExp(r'^(#{1,3})\s+(.*)$');
final RegExp _bullet = RegExp(r'^\s*[-*•]\s+(.*)$');
final RegExp _numbered = RegExp(r'^\s*(\d{1,3})[.)]\s+(.*)$');
final RegExp _quote = RegExp(r'^>\s?(.*)$');

/// Splits Markdown text into blocks. Works on half-written text too, so it
/// can render an answer while it streams in.
List<MdBlock> parseBlocks(String text) {
  final blocks = <MdBlock>[];
  final lines = text.replaceAll('\r\n', '\n').split('\n');
  final paragraph = <String>[];
  void flush() {
    if (paragraph.isNotEmpty) {
      blocks.add(MdBlock(BlockKind.paragraph, paragraph.join('\n')));
      paragraph.clear();
    }
  }

  var i = 0;
  while (i < lines.length) {
    final line = lines[i];
    if (line.trimLeft().startsWith('```')) {
      flush();
      final code = <String>[];
      i++;
      while (i < lines.length && !lines[i].trimLeft().startsWith('```')) {
        code.add(lines[i]);
        i++;
      }
      i++; // closing fence (or end of a half-written block)
      blocks.add(MdBlock(BlockKind.code, code.join('\n')));
      continue;
    }
    if (line.trim().isEmpty) {
      flush();
      i++;
      continue;
    }
    final h = _heading.firstMatch(line);
    final b = _bullet.firstMatch(line);
    final n = _numbered.firstMatch(line);
    final q = _quote.firstMatch(line);
    if (h != null) {
      flush();
      blocks.add(
        MdBlock(BlockKind.heading, h.group(2)!, level: h.group(1)!.length),
      );
    } else if (b != null) {
      flush();
      blocks.add(MdBlock(BlockKind.item, b.group(1)!, marker: '•'));
    } else if (n != null) {
      flush();
      blocks.add(
        MdBlock(BlockKind.item, n.group(2)!, marker: '${n.group(1)}.'),
      );
    } else if (q != null) {
      flush();
      blocks.add(MdBlock(BlockKind.quote, q.group(1)!));
    } else {
      paragraph.add(line);
    }
    i++;
  }
  flush();
  return blocks;
}

final RegExp _inline = RegExp(
  r'(\*\*(.+?)\*\*)|(`([^`]+)`)|(\*([^*\s][^*]*?)\*)|(_([^_\s][^_]*?)_)',
);

/// Turns **bold**, *italic*, _italic_ and `code` inside a line into styled
/// text.
List<InlineSpan> inlineSpans(String line, TextStyle base) {
  final spans = <InlineSpan>[];
  var start = 0;
  for (final m in _inline.allMatches(line)) {
    if (m.start > start) {
      spans.add(TextSpan(text: line.substring(start, m.start)));
    }
    if (m.group(2) != null) {
      spans.add(
        TextSpan(
          text: m.group(2),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      );
    } else if (m.group(4) != null) {
      spans.add(
        TextSpan(
          text: m.group(4),
          style: TextStyle(
            fontFamily: AurixTheme.monoFont,
            fontSize: (base.fontSize ?? 15) - 1,
            color: AurixColors.cyan,
            backgroundColor: AurixColors.background,
          ),
        ),
      );
    } else {
      spans.add(
        TextSpan(
          text: m.group(6) ?? m.group(8),
          style: const TextStyle(fontStyle: FontStyle.italic),
        ),
      );
    }
    start = m.end;
  }
  if (start < line.length) spans.add(TextSpan(text: line.substring(start)));
  return spans;
}
