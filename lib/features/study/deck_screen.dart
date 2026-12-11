import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/ai/ai_gateway.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/safety/safety.dart';
import '../../core/safety/safety_ui.dart';
import '../../core/study/ai_study.dart';
import '../../core/study/flashcards.dart';
import '../../core/widgets/aurix_background.dart';
import '../../core/widgets/aurix_button.dart';
import 'quiz_screen.dart';
import 'review_screen.dart';

/// One flashcard deck: review, quiz, add cards (by hand, from notes, or
/// with AI), edit and delete.
class DeckScreen extends ConsumerStatefulWidget {
  const DeckScreen({super.key, required this.deckId});

  final String deckId;

  @override
  ConsumerState<DeckScreen> createState() => _DeckScreenState();
}

class _DeckScreenState extends ConsumerState<DeckScreen> {
  bool _making = false;

  void _toast(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _addOne([Flashcard? card]) async {
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (_) => _CardDialog(card: card),
    );
    if (result == null) return;
    final cards = ref.read(flashcardsProvider.notifier);
    if (card == null) {
      final n = await cards.addCards(widget.deckId, [result]);
      if (mounted && n == 0) _toast('That card is already in the deck.');
    } else {
      await cards.editCard(card.id, result.$1, result.$2);
    }
  }

  Future<void> _fromNotes() async {
    final notes = await showDialog<String>(
      context: context,
      builder: (_) => const _NotesDialog(),
    );
    if (notes == null || notes.trim().isEmpty || !mounted) return;
    final pairs = cardsFromNotes(notes);
    final cards = ref.read(flashcardsProvider.notifier);
    if (pairs.isNotEmpty) {
      final n = await cards.addCards(widget.deckId, pairs);
      if (mounted) _toast('Added $n cards from your notes.');
      return;
    }
    // Notes without "term - meaning" lines: let the AI make cards.
    await _withAi(notes: notes);
  }

  Future<void> _withAi({String notes = ''}) async {
    final deck = ref
        .read(flashcardsProvider)
        .decks
        .where((d) => d.id == widget.deckId)
        .firstOrNull;
    if (deck == null) return;
    setState(() => _making = true);
    try {
      final pairs = await generateCards(
        ref.read(aiGatewayProvider),
        topic: deck.name,
        notes: notes,
      );
      final n =
          await ref.read(flashcardsProvider.notifier).addCards(deck.id, pairs);
      if (mounted) _toast('AURIX made $n new cards.');
    } on StudyAiException catch (e) {
      if (mounted) _toast(e.message);
    } catch (_) {
      if (mounted) _toast('Could not make cards. Please try again.');
    } finally {
      if (mounted) setState(() => _making = false);
    }
  }

  Future<void> _deleteDeck(Deck deck, int count) async {
    final ok = await gateAction(
      context,
      ref,
      ActionKind.deleteData,
      title: 'Delete "${deck.name}"?',
      detail: 'The deck and its $count cards will be deleted.',
      confirmLabel: 'Delete',
    );
    if (!ok || !mounted) return;
    await ref.read(flashcardsProvider.notifier).removeDeck(deck.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(flashcardsProvider);
    final deck = state.decks.where((d) => d.id == widget.deckId).firstOrNull;
    final now = ref.watch(studyClockProvider)();
    final textTheme = Theme.of(context).textTheme;
    if (deck == null) {
      return const Scaffold(body: Center(child: Text('Deck not found.')));
    }
    final cards = state.inDeck(deck.id);
    final due = cards.where((c) => isDue(c, now)).length;

    return Scaffold(
      key: const Key('screen-deck'),
      appBar: AppBar(
        backgroundColor: AurixColors.background,
        surfaceTintColor: Colors.transparent,
        title: Text(deck.name),
        actions: [
          IconButton(
            key: const Key('deck-delete'),
            tooltip: 'Delete deck',
            onPressed: () => _deleteDeck(deck, cards.length),
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: AurixBackground(
        child: ListView(
          padding: const EdgeInsets.all(AurixSpacing.lg),
          children: [
            Text(
              '${cards.length} cards · $due to review now',
              key: const Key('deck-summary'),
              style: textTheme.bodyMedium?.copyWith(
                color: AurixColors.textSecondary,
              ),
            ),
            const SizedBox(height: AurixSpacing.md),
            Row(
              children: [
                Expanded(
                  child: AurixButton(
                    key: const Key('deck-review'),
                    label: due > 0 ? 'Review $due' : 'Review all',
                    icon: Icons.style_outlined,
                    onPressed: cards.isEmpty
                        ? null
                        : () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => ReviewScreen(deckId: deck.id),
                              ),
                            ),
                  ),
                ),
                const SizedBox(width: AurixSpacing.sm),
                Expanded(
                  child: AurixButton(
                    key: const Key('deck-quiz'),
                    label: 'Quiz me',
                    icon: Icons.quiz_outlined,
                    variant: AurixButtonVariant.secondary,
                    onPressed: cards.length < 2
                        ? null
                        : () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => QuizScreen(
                                  title: deck.name,
                                  questions: quizFromCards([
                                    for (final c in cards) (c.front, c.back),
                                  ]),
                                ),
                              ),
                            ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AurixSpacing.lg),
            Wrap(
              spacing: AurixSpacing.sm,
              runSpacing: AurixSpacing.sm,
              children: [
                ActionChip(
                  key: const Key('deck-add-card'),
                  avatar: const Icon(Icons.add, size: 18),
                  label: const Text('Add card'),
                  onPressed: _addOne,
                ),
                ActionChip(
                  key: const Key('deck-from-notes'),
                  avatar: const Icon(Icons.notes, size: 18),
                  label: const Text('From my notes'),
                  onPressed: _making ? null : _fromNotes,
                ),
                ActionChip(
                  key: const Key('deck-ai'),
                  avatar: _making
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.auto_awesome, size: 18),
                  label: Text(_making ? 'Making cards…' : 'Make cards with AI'),
                  onPressed: _making ? null : _withAi,
                ),
              ],
            ),
            const SizedBox(height: AurixSpacing.lg),
            if (cards.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Text(
                  'No cards yet. Add one, paste notes like '
                  '"Photosynthesis - how plants make food", or let AURIX '
                  'make cards on "${deck.name}".',
                  key: const Key('deck-empty'),
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: AurixColors.textSecondary,
                  ),
                ),
              ),
            for (final c in cards)
              Card(
                key: Key('card-${c.id}'),
                color: AurixColors.surface,
                margin: const EdgeInsets.only(bottom: AurixSpacing.sm),
                child: ListTile(
                  title: Text(c.front),
                  subtitle: Text(
                    c.back,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: AurixColors.textSecondary,
                    ),
                  ),
                  onTap: () => _addOne(c),
                  trailing: IconButton(
                    key: Key('card-delete-${c.id}'),
                    tooltip: 'Delete card',
                    onPressed: () =>
                        ref.read(flashcardsProvider.notifier).removeCard(c.id),
                    icon: const Icon(Icons.close, size: 18),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CardDialog extends StatefulWidget {
  const _CardDialog({this.card});

  final Flashcard? card;

  @override
  State<_CardDialog> createState() => _CardDialogState();
}

class _CardDialogState extends State<_CardDialog> {
  late final _front = TextEditingController(text: widget.card?.front ?? '');
  late final _back = TextEditingController(text: widget.card?.back ?? '');

  @override
  void dispose() {
    _front.dispose();
    _back.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.card == null ? 'New card' : 'Edit card'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('card-front'),
              controller: _front,
              autofocus: true,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Question'),
            ),
            TextField(
              key: const Key('card-back'),
              controller: _back,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Answer'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('card-save'),
            onPressed: () {
              if (_front.text.trim().isEmpty || _back.text.trim().isEmpty) {
                return;
              }
              Navigator.pop(context, (_front.text, _back.text));
            },
            child: const Text('Save'),
          ),
        ],
      );
}

class _NotesDialog extends StatefulWidget {
  const _NotesDialog();

  @override
  State<_NotesDialog> createState() => _NotesDialogState();
}

class _NotesDialogState extends State<_NotesDialog> {
  final _notes = TextEditingController();

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Cards from notes'),
        content: TextField(
          key: const Key('notes-field'),
          controller: _notes,
          autofocus: true,
          minLines: 5,
          maxLines: 10,
          decoration: const InputDecoration(
            hintText: 'One per line, like "Term - meaning". Or paste a '
                'paragraph and AURIX will make cards from it.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('notes-save'),
            onPressed: () => Navigator.pop(context, _notes.text),
            child: const Text('Make cards'),
          ),
        ],
      );
}
