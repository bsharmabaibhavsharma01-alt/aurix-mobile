import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ai_keys.dart';

/// What the chat header and Home show about the AI.
@immutable
class AiStatus {
  const AiStatus({
    required this.ready,
    required this.label,
    required this.hint,
    this.needsKey = false,
  });

  /// A real AI brain can answer.
  final bool ready;

  /// Short line under the AURIX name in the chat.
  final String label;

  /// Longer line on the empty chat screen.
  final String hint;

  /// No key saved yet: show the "Add a free AI key" button.
  final bool needsKey;
}

final aiStatusProvider = Provider<AiStatus>((ref) {
  final keys = ref.watch(aiKeysProvider).value ?? const AiKeys();
  if (keys.any) {
    return const AiStatus(
      ready: false,
      label: 'Demo mode · key saved, AI connects on Day 11',
      hint: 'Your key is saved. Real AI answers start on Days 11–13; '
          'until then AURIX replies in demo mode.',
    );
  }
  return const AiStatus(
    ready: false,
    label: 'Demo mode · real AI from Day 11',
    hint: 'Real AI answers start on Days 11–13. Add your free Gemini key '
        'now so it is ready.',
    needsKey: true,
  );
});
