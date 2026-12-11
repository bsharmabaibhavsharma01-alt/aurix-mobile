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
  final gemini = keys.has(AiService.gemini);
  final groq = keys.has(AiService.groq);
  if (gemini && groq) {
    return const AiStatus(
      ready: true,
      label: 'Online · Gemini, Groq backup',
      hint: 'Ask anything. Gemini answers live; Groq steps in if Gemini is '
          'busy.',
    );
  }
  if (gemini) {
    return const AiStatus(
      ready: true,
      label: 'Online · Gemini',
      hint: 'Ask anything. Gemini answers live. Add a free Groq key in '
          'Settings for a backup brain.',
    );
  }
  if (groq) {
    return const AiStatus(
      ready: true,
      label: 'Online · Groq',
      hint: 'Ask anything. Groq answers live. Add a free Gemini key for the '
          'main brain.',
    );
  }
  return const AiStatus(
    ready: false,
    label: 'Offline · no AI key yet',
    hint: 'Offline I can tell the time and date and do sums. Add a free '
        'Gemini key in Settings for real answers.',
    needsKey: true,
  );
});
