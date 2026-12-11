import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../security/secret_store.dart';

/// The AI services AURIX can talk to. Gemini is the main one, Groq the
/// backup.
enum AiService {
  gemini(
    id: 'gemini',
    label: 'Gemini',
    owner: 'Google',
    // Older Gemini keys start with "AIza"; newer ones start with "AQ".
    keyPrefixes: ['AIza', 'AQ'],
    keySite: 'aistudio.google.com/apikey',
  ),
  groq(
    id: 'groq',
    label: 'Groq',
    owner: 'Groq',
    keyPrefixes: ['gsk_'],
    keySite: 'console.groq.com/keys',
  );

  const AiService({
    required this.id,
    required this.label,
    required this.owner,
    required this.keyPrefixes,
    required this.keySite,
  });

  final String id;
  final String label;
  final String owner;

  /// How this service's keys usually start; used for a gentle warning.
  final List<String> keyPrefixes;

  /// "AIza… or AQ…", for hints in Settings.
  String get keyPrefixHint => keyPrefixes.map((p) => '$p…').join(' or ');

  /// True when [key] starts like this service's keys (any letter case).
  bool looksLikeKey(String key) {
    final k = key.trim().toLowerCase();
    return keyPrefixes.any((p) => k.startsWith(p.toLowerCase()));
  }

  /// Where a free key is made.
  final String keySite;

  String get storageKey => 'ai.key.$id';
}

/// The API keys the user has saved. Never logged or sent anywhere except
/// to the service the key belongs to.
@immutable
class AiKeys {
  const AiKeys({this.gemini, this.groq});

  final String? gemini;
  final String? groq;

  String? of(AiService service) => service == AiService.gemini ? gemini : groq;

  bool has(AiService service) => (of(service) ?? '').isNotEmpty;

  bool get any => has(AiService.gemini) || has(AiService.groq);

  AiKeys withKey(AiService service, String? value) =>
      service == AiService.gemini
          ? AiKeys(gemini: value, groq: groq)
          : AiKeys(gemini: gemini, groq: value);

  @override
  bool operator ==(Object other) =>
      other is AiKeys && other.gemini == gemini && other.groq == groq;

  @override
  int get hashCode => Object.hash(gemini, groq);
}

/// Shows only the start and the last 4 characters: "AIza••••••3xQ9".
String maskKey(String key) {
  final k = key.trim();
  if (k.length <= 8) return '••••';
  return '${k.substring(0, 4)}••••••${k.substring(k.length - 4)}';
}

/// Problems worth telling the user about before saving a key. Empty when
/// the key looks fine. These are hints, not hard rules.
List<String> keyWarnings(AiService service, String key) {
  final k = key.trim();
  final warnings = <String>[];
  if (k.isEmpty) return warnings;
  if (k.contains(RegExp(r'\s'))) {
    warnings.add('The key has a space in it. Copy it again without spaces.');
  }
  if (!service.looksLikeKey(k)) {
    final starts = service.keyPrefixes.map((p) => '"$p"').join(' or ');
    warnings.add(
      '${service.label} keys usually start with $starts. '
      'Check you copied the right key.',
    );
  }
  if (k.length < 20) {
    warnings.add('The key looks too short.');
  }
  return warnings;
}

final aiKeysProvider =
    AsyncNotifierProvider<AiKeysController, AiKeys>(AiKeysController.new);

class AiKeysController extends AsyncNotifier<AiKeys> {
  SecretStore get _store => ref.read(secretStoreProvider);

  @override
  Future<AiKeys> build() async {
    final store = ref.watch(secretStoreProvider);
    final gemini = await store.read(AiService.gemini.storageKey);
    final groq = await store.read(AiService.groq.storageKey);
    return AiKeys(gemini: gemini, groq: groq);
  }

  Future<void> save(AiService service, String key) async {
    final clean = key.trim();
    if (clean.isEmpty) return remove(service);
    await _store.write(service.storageKey, clean);
    final current = state.value ?? const AiKeys();
    state = AsyncData(current.withKey(service, clean));
  }

  Future<void> remove(AiService service) async {
    await _store.delete(service.storageKey);
    final current = state.value ?? const AiKeys();
    state = AsyncData(current.withKey(service, null));
  }
}
