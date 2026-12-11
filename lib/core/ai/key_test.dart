import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ai_keys.dart';
import 'aurix_gateway.dart';

/// Checks a saved key with its service, without using the answer limit.
Future<KeyCheck> testKey(WidgetRef ref, AiService service, String key) =>
    switch (service) {
      AiService.gemini => checkGeminiKey(ref.read(geminiClientProvider), key),
      AiService.groq => checkGroqKey(ref.read(groqClientProvider), key),
    };
