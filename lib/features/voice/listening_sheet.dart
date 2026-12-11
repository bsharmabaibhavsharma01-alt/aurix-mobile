import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/voice/voice.dart';
import '../../core/widgets/aurix_button.dart';
import 'voice_orb.dart';

/// Opens the listening sheet; returns what was said, or null.
Future<String?> showListeningSheet(BuildContext context) {
  HapticFeedback.mediumImpact();
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: AurixColors.surfaceHigh,
    isScrollControlled: true,
    builder: (context) => const ListeningSheet(),
  );
}

/// Listens to the user, showing the words as they are heard.
class ListeningSheet extends ConsumerStatefulWidget {
  const ListeningSheet({super.key});

  @override
  ConsumerState<ListeningSheet> createState() => _ListeningSheetState();
}

class _ListeningSheetState extends ConsumerState<ListeningSheet> {
  StreamSubscription<HearEvent>? _sub;
  String _words = '';
  double _level = 0;
  HearError? _error;
  bool _done = false;
  late final VoiceInput _input;

  @override
  void initState() {
    super.initState();
    final input = _input = ref.read(voiceInputProvider);
    final locale = ref.read(voiceLocaleProvider);
    _sub = input.listen(locale).listen((event) {
      if (!mounted) return;
      switch (event) {
        case HearPartial(:final text):
          setState(() => _words = text);
        case HearLevel(:final level):
          setState(() => _level = level);
        case HearFinal(:final text):
          _done = true;
          Navigator.of(context).pop(text.trim());
        case HearError():
          setState(() => _error = event);
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    if (!_done) _input.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final locale = ref.watch(voiceLocaleProvider);
    final error = _error;
    return SafeArea(
      key: const Key('listening-sheet'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              error != null
                  ? 'Voice problem'
                  : (locale == 'hi-IN' ? 'बोलिए…' : 'Listening…'),
              style: textTheme.titleLarge,
            ),
            const SizedBox(height: AurixSpacing.lg),
            VoiceOrb(level: _level, active: error == null),
            const SizedBox(height: AurixSpacing.lg),
            Text(
              error?.message ??
                  (_words.isEmpty
                      ? 'Speak now. I stop when you pause.'
                      : _words),
              key: const Key('listening-words'),
              textAlign: TextAlign.center,
              style: textTheme.bodyLarge?.copyWith(
                color: error != null
                    ? AurixColors.warning
                    : (_words.isEmpty
                        ? AurixColors.textSecondary
                        : AurixColors.textPrimary),
              ),
            ),
            const SizedBox(height: AurixSpacing.xl),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AurixButton(
                  key: const Key('listening-cancel'),
                  label: error != null ? 'Close' : 'Cancel',
                  variant: AurixButtonVariant.ghost,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                if (error == null) ...[
                  const SizedBox(width: AurixSpacing.md),
                  AurixButton(
                    key: const Key('listening-done'),
                    label: 'Done',
                    icon: Icons.check,
                    onPressed: () {
                      if (_words.trim().isEmpty) {
                        ref.read(voiceInputProvider).stop();
                        return;
                      }
                      _done = true;
                      ref.read(voiceInputProvider).stop();
                      Navigator.of(context).pop(_words.trim());
                    },
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
