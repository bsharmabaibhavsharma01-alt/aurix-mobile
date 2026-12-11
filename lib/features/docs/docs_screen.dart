import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/docs/doc_text.dart';
import '../../core/docs/documents.dart';
import '../../core/safety/safety.dart';
import '../../core/widgets/aurix_background.dart';
import '../../core/widgets/aurix_button.dart';
import '../chat/conversations_screen.dart';
import 'doc_screen.dart';

/// Files and documents: add a PDF, Word or text file and ask about it.
class DocsScreen extends ConsumerStatefulWidget {
  const DocsScreen({super.key});

  @override
  ConsumerState<DocsScreen> createState() => _DocsScreenState();
}

class _DocsScreenState extends ConsumerState<DocsScreen> {
  bool _reading = false;

  void _toast(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _add() async {
    setState(() => _reading = true);
    try {
      final file = await ref.read(filePickerProvider).pick();
      if (file == null) return;
      // Picking the file is the user's approval; it is still checked and
      // logged, so "Blocked" in Safety stops it.
      final d = await ref.read(safetyProvider.notifier).check(
            ActionKind.readFiles,
            detail: file.name,
            ask: (_, __) async => true,
          );
      if (!passed(d)) {
        _toast('Reading files is blocked in Settings → Safety.');
        return;
      }
      final text = await extractText(
        file.name,
        file.bytes,
        pdf: ref.read(pdfTextReaderProvider),
      );
      final doc = await ref.read(documentsProvider.notifier).add(
            name: file.name,
            kind: kindOf(file.name),
            text: text.text,
            pages: text.pages,
          );
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => DocScreen(docId: doc.id)),
      );
    } on DocReadException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast('This file could not be read.');
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final docs = ref.watch(documentsProvider);
    final now = DateTime.now();
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      key: const Key('screen-docs'),
      appBar: AppBar(
        backgroundColor: AurixColors.background,
        surfaceTintColor: Colors.transparent,
        title: const Text('Files and documents'),
      ),
      body: AurixBackground(
        child: ListView(
          padding: const EdgeInsets.all(AurixSpacing.lg),
          children: [
            AurixButton(
              key: const Key('docs-add'),
              label: _reading ? 'Reading…' : 'Add a file',
              icon: Icons.upload_file,
              loading: _reading,
              expand: true,
              onPressed: _reading ? null : _add,
            ),
            const SizedBox(height: AurixSpacing.sm),
            Text(
              'PDF, Word (.docx) and text files. AURIX keeps only the text, '
              'encrypted on this phone, and sends the needed parts to the AI '
              'when you ask.',
              style: textTheme.bodySmall?.copyWith(
                color: AurixColors.textSecondary,
              ),
            ),
            const SizedBox(height: AurixSpacing.lg),
            if (docs.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 40),
                child: Text(
                  'No files yet. Add your notes or a chapter PDF and ask '
                  'for a summary, key points, flashcards or a quiz.',
                  key: const Key('docs-empty'),
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: AurixColors.textSecondary,
                  ),
                ),
              ),
            for (final d in docs)
              Card(
                key: Key('doc-${d.id}'),
                color: AurixColors.surface,
                margin: const EdgeInsets.only(bottom: AurixSpacing.sm),
                child: ListTile(
                  leading: Icon(
                    d.kind == 'pdf'
                        ? Icons.picture_as_pdf_outlined
                        : (d.kind == 'docx'
                            ? Icons.article_outlined
                            : Icons.description_outlined),
                    color: AurixColors.cyan,
                  ),
                  title: Text(d.name),
                  subtitle: Text(
                    '${d.pages > 0 ? '${d.pages} pages · ' : ''}'
                    '${d.words} words · ${whenLabel(d.addedAt, now)}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => DocScreen(docId: d.id),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
