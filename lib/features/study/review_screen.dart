import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/study/flashcards.dart';
import '../../core/widgets/aurix_background.dart';
import '../../core/widgets/aurix_button.dart';

/// Reviews a deck one card at a time: due cards first; when none are due,
/// every card.
class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({super.key, required this.deckId});

  final String deckId;

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  late final List<String> _queue;
  int _index = 0;
  bool _flipped = false;
  int _knew = 0;

  @override
  void initState() {
    super.initState();
    final now = ref.read(studyClockProvider)();
    final cards = ref.read(flashcardsProvider).inDeck(widget.deckId);
    final due = cards.where((c) => isDue(c, now)).toList();
    final list = due.isNotEmpty ? due : cards;
    list.sort((a, b) => a.box.compareTo(b.box));
    _queue = [for (final c in list) c.id];
  }

  Future<void> _answer(bool knew) async {
    await ref
        .read(flashcardsProvider.notifier)
        .review(_queue[_index], knew: knew);
    setState(() {
      if (knew) _knew++;
      _index++;
      _flipped = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final cards = ref.watch(flashcardsProvider).cards;
    final finished = _index >= _queue.length;
    final card = finished
        ? null
        : cards.where((c) => c.id == _queue[_index]).firstOrNull;

    return Scaffold(
      key: const Key('screen-review'),
      appBar: AppBar(
        backgroundColor: AurixColors.background,
        surfaceTintColor: Colors.transparent,
        title: Text(
          finished ? 'Done' : 'Card ${_index + 1} of ${_queue.length}',
        ),
      ),
      body: AurixBackground(
        child: Padding(
          padding: const EdgeInsets.all(AurixSpacing.xl),
          child: finished || card == null
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.emoji_events_outlined,
                        size: 64, color: AurixColors.warning),
                    const SizedBox(height: AurixSpacing.lg),
                    Text(
                      'You knew $_knew of ${_queue.length}.',
                      key: const Key('review-result'),
                      style: textTheme.titleLarge,
                    ),
                    const SizedBox(height: AurixSpacing.sm),
                    Text(
                      'Cards you missed come back today; the rest come back '
                      'later, spaced out.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium?.copyWith(
                        color: AurixColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AurixSpacing.xl),
                    AurixButton(
                      key: const Key('review-done'),
                      label: 'Finish',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: GestureDetector(
                        key: const Key('review-card'),
                        onTap: () => setState(() => _flipped = !_flipped),
                        child: AnimatedContainer(
                          duration: AurixDurations.normal,
                          padding: const EdgeInsets.all(AurixSpacing.xl),
                          decoration: BoxDecoration(
                            color: _flipped
                                ? AurixColors.surfaceHigh
                                : AurixColors.surface,
                            borderRadius: BorderRadius.circular(AurixRadius.lg),
                            border: Border.all(
                              color: _flipped
                                  ? AurixColors.cyan
                                  : AurixColors.purple,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: SingleChildScrollView(
                            child: Text(
                              _flipped ? card.back : card.front,
                              key: const Key('review-text'),
                              textAlign: TextAlign.center,
                              style: textTheme.titleLarge,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AurixSpacing.md),
                    if (!_flipped)
                      AurixButton(
                        key: const Key('review-show'),
                        label: 'Show answer',
                        expand: true,
                        onPressed: () => setState(() => _flipped = true),
                      )
                    else
                      Row(
                        children: [
                          Expanded(
                            child: AurixButton(
                              key: const Key('review-again'),
                              label: 'Again',
                              variant: AurixButtonVariant.secondary,
                              onPressed: () => _answer(false),
                            ),
                          ),
                          const SizedBox(width: AurixSpacing.md),
                          Expanded(
                            child: AurixButton(
                              key: const Key('review-knew'),
                              label: 'I knew it',
                              onPressed: () => _answer(true),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}
