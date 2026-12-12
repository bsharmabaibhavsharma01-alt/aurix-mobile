import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/ai/ai_gateway.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/docs/doc_ai.dart';
import '../../core/docs/doc_text.dart';
import '../../core/docs/documents.dart';
import '../../core/safety/safety.dart';
import '../../core/safety/safety_ui.dart';
import '../../core/study/ai_study.dart';
import '../../core/study/flashcards.dart';
import '../../core/widgets/aurix_background.dart';
import '../chat/widgets/markdown_lite.dart';
import '../study/deck_screen.dart';
import '../study/quiz_screen.dart';

/// One file: summary, key points, questions, flashcards and a quiz.
class DocScreen extends ConsumerStatefulWidget {
  const DocScreen({super.key, required this.docId});

  final String docId;

  @override
  ConsumerState<DocScreen> createState() => _DocScreenState();
}

class _DocScreenState extends ConsumerState<DocScreen> {
  final _question = TextEditingController();
  String? _busy;
  String? _answerTitle;
  String? _answer;

  @override
  void dispose() {
    _question.dispose();
    super.dispose();
  }

  void _toast(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _run(String label, Future<void> Function(DocItem) work) async {
    final doc = ref
        .read(documentsProvider)
        .where((d) => d.id == widget.docId)
        .firstOrNull;
    if (doc == null || _busy != null) return;
    setState(() => _busy = label);
    try {
      await work(doc);
    } on StudyAiException catch (e) {
      if (mounted) _toast(e.message);
    } catch (_) {
      if (mounted) _toast('Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _task(DocTask task) => _run(task.label, (doc) async {
        final text = await runDocTask(ref.read(aiGatewayProvider), doc, task);
        if (mounted) {
          setState(() {
            _answerTitle = task.label;
            _answer = text;
          });
        }
      });

  Future<void> _ask() async {
    final q = _question.text.trim();
    if (q.isEmpty) return;
    await _run('Answer', (doc) async {
      final text = await askDoc(ref.read(aiGatewayProvider), doc, q);
      if (mounted) {
        setState(() {
          _answerTitle = q;
          _answer = text;
        });
      }
    });
  }

  Future<void> _cards() => _run('Flashcards', (doc) async {
        final pairs = await generateCards(
          ref.read(aiGatewayProvider),
          topic: doc.name,
          notes: relevantText(doc.text, doc.name, maxChars: 12000),
          count: 15,
        );
        final cards = ref.read(flashcardsProvider.notifier);
        final deck = await cards.addDeck(_baseName(doc.name));
        await cards.addCards(deck.id, pairs);
        if (!mounted) return;
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => DeckScreen(deckId: deck.id)),
        );
      });

  Future<void> _quiz() => _run('Quiz', (doc) async {
        final qs = await generateQuiz(
          ref.read(aiGatewayProvider),
          topic: doc.name,
          notes: relevantText(doc.text, doc.name, maxChars: 12000),
        );
        if (!mounted) return;
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => QuizScreen(title: doc.name, questions: qs),
          ),
        );
      });

  Future<void> _delete(DocItem doc) async {
    final ok = await gateAction(
      context,
      ref,
      ActionKind.deleteData,
      title: 'Delete "${doc.name}"?',
      detail: 'AURIX will delete its copy of the text. The file on your '
          'phone is not touched.',
      confirmLabel: 'Delete',
    );
    if (!ok || !mounted) return;
    await ref.read(documentsProvider.notifier).remove(doc.id);
    if (mounted) Navigator.of(context).pop();
  }

  void _showText(DocItem doc) => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            appBar: AppBar(title: Text(doc.name)),
            // Drawn a paragraph at a time, so a long file opens at once
            // even on a slow phone.
            body: SelectionArea(
              child: ListView.builder(
                key: const Key('doc-full-text'),
                padding: const EdgeInsets.all(AurixSpacing.lg),
                itemCount: paragraphs(doc.text).length,
                itemBuilder: (context, i) => Padding(
                  padding: const EdgeInsets.only(bottom: AurixSpacing.sm),
                  child: Text(paragraphs(doc.text)[i]),
                ),
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final doc = ref
        .watch(documentsProvider)
        .where((d) => d.id == widget.docId)
        .firstOrNull;
    final textTheme = Theme.of(context).textTheme;
    if (doc == null) {
      return const Scaffold(body: Center(child: Text('File not found.')));
    }
    Widget action(String key, String label, IconData icon, VoidCallback f) =>
        ActionChip(
          key: Key(key),
          avatar: _busy == label
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(icon, size: 18),
          label: Text(label),
          onPressed: _busy == null ? f : null,
        );

    return Scaffold(
      key: const Key('screen-doc'),
      appBar: AppBar(
        backgroundColor: AurixColors.background,
        surfaceTintColor: Colors.transparent,
        title: Text(doc.name, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            key: const Key('doc-text'),
            tooltip: 'Show text',
            onPressed: () => _showText(doc),
            icon: const Icon(Icons.notes),
          ),
          IconButton(
            key: const Key('doc-delete'),
            tooltip: 'Delete',
            onPressed: () => _delete(doc),
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: AurixBackground(
        child: ListView(
          padding: const EdgeInsets.all(AurixSpacing.lg),
          children: [
            Text(
              '${doc.kind.toUpperCase()} · '
              '${doc.pages > 0 ? '${doc.pages} pages · ' : ''}'
              '${doc.words} words',
              key: const Key('doc-info'),
              style: textTheme.bodySmall?.copyWith(
                color: AurixColors.textSecondary,
              ),
            ),
            const SizedBox(height: AurixSpacing.md),
            Wrap(
              spacing: AurixSpacing.sm,
              runSpacing: AurixSpacing.sm,
              children: [
                action('doc-summary', DocTask.summary.label, Icons.short_text,
                    () => _task(DocTask.summary)),
                action('doc-points', DocTask.keyPoints.label,
                    Icons.format_list_bulleted, () => _task(DocTask.keyPoints)),
                action('doc-simple', DocTask.simple.label, Icons.child_care,
                    () => _task(DocTask.simple)),
                action('doc-cards', 'Flashcards', Icons.style_outlined, _cards),
                action('doc-quiz', 'Quiz', Icons.quiz_outlined, _quiz),
              ],
            ),
            const SizedBox(height: AurixSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('doc-question'),
                    controller: _question,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _ask(),
                    decoration: const InputDecoration(
                      hintText: 'Ask about this file',
                    ),
                  ),
                ),
                IconButton(
                  key: const Key('doc-ask'),
                  tooltip: 'Ask',
                  onPressed: _busy == null ? _ask : null,
                  icon: _busy == 'Answer'
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send),
                  color: AurixColors.cyan,
                ),
              ],
            ),
            if (_answer != null) ...[
              const SizedBox(height: AurixSpacing.lg),
              Text(_answerTitle ?? '', style: textTheme.titleSmall),
              const SizedBox(height: AurixSpacing.sm),
              Container(
                key: const Key('doc-answer'),
                padding: const EdgeInsets.all(AurixSpacing.lg),
                decoration: BoxDecoration(
                  color: AurixColors.surface,
                  borderRadius: BorderRadius.circular(AurixRadius.md),
                ),
                child: MarkdownLite(_answer!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

String _baseName(String name) {
  final dot = name.lastIndexOf('.');
  return dot > 0 ? name.substring(0, dot) : name;
}
