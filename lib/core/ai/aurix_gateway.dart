import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../settings/settings_controller.dart';
import 'ai_gateway.dart';
import 'ai_keys.dart';
import 'ai_types.dart';
import 'gemini_client.dart';
import 'groq_client.dart';
import 'http_support.dart';
import 'offline_brain.dart';

const String geminiModelPrefKey = 'ai.gemini.model';
const String groqModelPrefKey = 'ai.groq.model';

final geminiClientProvider = Provider<GeminiClient>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return GeminiClient(
    ref.watch(httpClientProvider),
    model: prefs.getString(geminiModelPrefKey),
  );
});

final groqClientProvider = Provider<GroqClient>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return GroqClient(
    ref.watch(httpClientProvider),
    model: prefs.getString(groqModelPrefKey),
  );
});

/// Current time for the gateway's offline answers; tests fix it.
final gatewayClockProvider =
    Provider<DateTime Function()>((ref) => DateTime.now);

/// AURIX's real gateway.
///
/// 1. Gemini answers first.
/// 2. If Gemini fails before writing anything (limit reached, server
///    trouble, no internet, wrong key), Groq answers instead.
/// 3. If no brain can answer, simple questions (time, date, sums,
///    greetings) still get an offline answer; anything else shows the error.
///
/// A retired model is swapped for the best available one automatically.
class AurixGateway implements AiGateway {
  AurixGateway({
    required this.loadKeys,
    required this.gemini,
    required this.groq,
    required this.prefs,
    required this.offline,
  });

  final Future<AiKeys> Function() loadKeys;
  final GeminiClient gemini;
  final GroqClient groq;
  final SharedPreferences prefs;
  final OfflineBrain Function() offline;

  @override
  Stream<AiEvent> reply(AiRequest request) async* {
    final keys = await loadKeys();
    final brains = <(AiEngine, String)>[
      if (keys.has(AiService.gemini)) (AiEngine.gemini, keys.gemini!),
      if (keys.has(AiService.groq)) (AiEngine.groq, keys.groq!),
    ];

    AiException? lastError;
    AiEngine? failed;
    for (final (engine, key) in brains) {
      var wrote = false;
      try {
        await for (final text in _stream(engine, request, key)) {
          if (!wrote) {
            wrote = true;
            yield AiStarted(engine);
            if (failed != null) {
              final why = lastError?.message.trim() ?? '';
              yield AiNotice(
                why.isEmpty
                    ? '${failed.label} could not answer, so ${engine.label} did.'
                    : '${failed.label} could not answer, so ${engine.label} '
                        'did. ${failed.label}: $why',
              );
            }
          }
          yield AiText(text);
        }
        return;
      } on AiException catch (e) {
        // Half an answer cannot be finished by another brain.
        if (wrote || !e.canFallBack) rethrow;
        lastError = e;
        failed = engine;
      }
    }

    final local = offline().answer(request.lastUserText);
    if (local != null) {
      yield const AiStarted(AiEngine.offline);
      final why = lastError == null
          ? 'Offline answer: no AI key saved yet.'
          : 'Offline answer: ${lastError.message}';
      yield AiNotice(why);
      yield AiText(local);
      return;
    }
    throw lastError ??
        const AiException(
          AiErrorKind.noKey,
          'Add your free Gemini key in Settings, and AURIX can answer.',
        );
  }

  Stream<String> _stream(AiEngine engine, AiRequest request, String key) =>
      engine == AiEngine.gemini
          ? _withModelSwitch(
              () => gemini.stream(request, key),
              current: () => gemini.model,
              list: () => gemini.chatModels(key),
              use: (m) {
                gemini.model = m;
                return prefs.setString(geminiModelPrefKey, m);
              },
            )
          : _withModelSwitch(
              () => groq.stream(request, key),
              current: () => groq.model,
              list: () => groq.chatModels(key),
              use: (m) {
                groq.model = m;
                return prefs.setString(groqModelPrefKey, m);
              },
            );

  /// Runs [start]. If the model fails before writing anything because the
  /// model is gone (404), its free limit is used up (429), it sent an empty
  /// answer or the server had trouble, tries up to two other models the key
  /// can use, and remembers the one that answers. A wrong key, no internet
  /// or a safety block is not a model problem, so those are passed on.
  Stream<String> _withModelSwitch(
    Stream<String> Function() start, {
    required String Function() current,
    required Future<List<String>> Function() list,
    required Future<void> Function(String) use,
  }) async* {
    final tried = <String>{};
    List<String>? models;
    while (true) {
      tried.add(current());
      var wrote = false;
      try {
        await for (final t in start()) {
          wrote = true;
          yield t;
        }
        return;
      } on AiException catch (e) {
        if (wrote || !_modelMayHelp(e) || tried.length >= 3) rethrow;
        try {
          models ??= await list();
        } catch (_) {
          throw e;
        }
        final next = models.where((m) => !tried.contains(m)).firstOrNull;
        if (next == null) rethrow;
        await use(next);
      }
    }
  }

  static bool _modelMayHelp(AiException e) =>
      e.statusCode == 404 ||
      e.kind == AiErrorKind.rateLimited ||
      e.kind == AiErrorKind.server ||
      (e.kind == AiErrorKind.unknown && e.statusCode != null);
}

final aiGatewayProvider = Provider<AiGateway>((ref) {
  return AurixGateway(
    loadKeys: () => ref.read(aiKeysProvider.future),
    gemini: ref.watch(geminiClientProvider),
    groq: ref.watch(groqClientProvider),
    prefs: ref.watch(sharedPreferencesProvider),
    offline: () {
      final settings = ref.read(settingsProvider);
      return OfflineBrain(
        now: ref.read(gatewayClockProvider)(),
        name: settings.firstName,
        language: settings.language,
      );
    },
  );
});

/// Result of the "Test" button next to a saved key.
class KeyCheck {
  const KeyCheck({required this.ok, required this.message});

  final bool ok;
  final String message;
}

/// Checks a key by listing the models it can use (this does not use up
/// the free answer limit).
Future<KeyCheck> checkGeminiKey(GeminiClient client, String key) async {
  try {
    final models = await client.chatModels(key);
    if (models.isEmpty) {
      return const KeyCheck(
        ok: false,
        message: 'The key works, but it has no chat models.',
      );
    }
    return KeyCheck(
      ok: true,
      message: 'The key works. AURIX will use ${client.model}. '
          '${models.length} chat models are available.',
    );
  } on AiException catch (e) {
    return KeyCheck(ok: false, message: e.message);
  }
}

Future<KeyCheck> checkGroqKey(GroqClient client, String key) async {
  try {
    final models = await client.chatModels(key);
    if (models.isEmpty) {
      return const KeyCheck(
        ok: false,
        message: 'The key works, but it has no chat models.',
      );
    }
    return KeyCheck(
      ok: true,
      message: 'The key works. AURIX will use ${client.model} as the backup '
          'brain. ${models.length} chat models are available.',
    );
  } on AiException catch (e) {
    return KeyCheck(ok: false, message: e.message);
  }
}
