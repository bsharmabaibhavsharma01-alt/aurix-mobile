import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/memory/memory.dart';
import '../../core/safety/safety.dart';

/// Carries out the waiting memory offer after the user's tap. The tap is
/// the approval, so the safety check is logged as approved. Returns a short
/// line to show, or null when nothing changed.
Future<String?> acceptMemoryOffer(WidgetRef ref) async {
  final offer = ref.read(memoryOfferProvider);
  if (offer == null) return null;
  ref.read(memoryOfferProvider.notifier).dismiss();
  final safety = ref.read(safetyProvider.notifier);
  final memories = ref.read(memoriesProvider.notifier);
  switch (offer.kind) {
    case MemoryOfferKind.save:
      final d = await safety.check(
        ActionKind.rememberFacts,
        detail: offer.text,
        ask: (_, __) async => true,
      );
      if (!passed(d)) return 'Remembering is blocked in Safety.';
      final saved = await memories.add(offer.text, source: offer.source);
      return saved == null ? 'Already remembered.' : 'Remembered.';
    case MemoryOfferKind.forget:
      final d = await safety.check(
        ActionKind.deleteData,
        detail: 'Forget: ${offer.items.map((m) => m.text).join('; ')}',
        ask: (_, __) async => true,
      );
      if (!passed(d)) return 'Deleting is blocked in Safety.';
      for (final m in offer.items) {
        await memories.remove(m.id);
      }
      return 'Forgotten.';
  }
}

/// A small card above the chat box: "Remember this?" or "Forget this?".
class MemoryOfferCard extends ConsumerWidget {
  const MemoryOfferCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offer = ref.watch(memoryOfferProvider);
    if (offer == null) return const SizedBox.shrink();
    final textTheme = Theme.of(context).textTheme;
    final forget = offer.kind == MemoryOfferKind.forget;
    final text =
        forget ? offer.items.map((m) => m.text).join('\n') : offer.text;

    Future<void> accept() async {
      final messenger = ScaffoldMessenger.maybeOf(context);
      final result = await acceptMemoryOffer(ref);
      if (result != null) {
        messenger?.showSnackBar(SnackBar(content: Text(result)));
      }
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Material(
        key: const Key('memory-offer'),
        color: AurixColors.surfaceHigh,
        borderRadius: BorderRadius.circular(AurixRadius.md),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
          child: Row(
            children: [
              Icon(
                forget ? Icons.delete_outline : Icons.psychology_outlined,
                color: forget ? AurixColors.warning : AurixColors.purple,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      forget ? 'Forget this?' : 'Remember this?',
                      style: textTheme.labelMedium?.copyWith(
                        color: AurixColors.textSecondary,
                      ),
                    ),
                    Text(
                      text,
                      key: const Key('memory-offer-text'),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              TextButton(
                key: const Key('memory-offer-no'),
                onPressed: ref.read(memoryOfferProvider.notifier).dismiss,
                child: const Text('No'),
              ),
              TextButton(
                key: const Key('memory-offer-yes'),
                onPressed: accept,
                child: Text(
                  forget ? 'Forget' : 'Remember',
                  style: TextStyle(
                    color: forget ? AurixColors.warning : AurixColors.cyan,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
