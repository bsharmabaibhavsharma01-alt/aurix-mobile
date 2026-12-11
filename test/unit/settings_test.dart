import 'package:aurix/core/ai/ai_keys.dart';
import 'package:aurix/core/security/secret_store.dart';
import 'package:aurix/core/settings/app_language.dart';
import 'package:aurix/core/settings/app_settings.dart';
import 'package:aurix/core/settings/settings_controller.dart';
import 'package:aurix/features/home/greeting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _container({
  Map<String, Object> prefs = const {},
  SecretStore? secrets,
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final instance = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(instance),
      secretStoreProvider.overrideWithValue(secrets ?? MemorySecretStore()),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('First name comes from the full name', () {
    expect(const AppSettings(name: '  Baibhav   Sharma ').firstName, 'Baibhav');
    expect(const AppSettings().firstName, '');
  });

  test('Greeting adds the name and follows the language', () {
    final morning = DateTime(2026, 12, 11, 8);
    expect(greetingFor(morning), 'Good morning');
    expect(greetingFor(morning, name: 'Baibhav'), 'Good morning, Baibhav');
    expect(
      greetingFor(morning, language: AppLanguage.hindi, name: 'Baibhav'),
      'सुप्रभात, Baibhav',
    );
    expect(
      greetingFor(DateTime(2026, 12, 11, 22), language: AppLanguage.hinglish),
      'Shubh ratri',
    );
  });

  test('Hindi date uses Hindi weekday and month names', () {
    expect(
      formatLongDate(DateTime(2026, 12, 11), language: AppLanguage.hindi),
      'शुक्रवार, 11 दिसंबर',
    );
  });

  test('Unknown language codes fall back to English', () {
    expect(AppLanguage.fromCode('xx'), AppLanguage.english);
    expect(AppLanguage.fromCode('hi'), AppLanguage.hindi);
  });

  test('Settings are saved and read back', () async {
    final container = await _container();
    final controller = container.read(settingsProvider.notifier);
    await controller.setName('  Baibhav   Sharma ');
    await controller.setLanguage(AppLanguage.hinglish);
    await controller.completeOnboarding();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('settings.name'), 'Baibhav Sharma');
    expect(prefs.getString('settings.language'), 'hinglish');
    expect(prefs.getBool('settings.onboarded'), isTrue);

    final reread = await _container(prefs: {
      'settings.name': 'Baibhav Sharma',
      'settings.language': 'hinglish',
      'settings.onboarded': true,
    });
    expect(
      reread.read(settingsProvider),
      const AppSettings(
        name: 'Baibhav Sharma',
        language: AppLanguage.hinglish,
        onboarded: true,
      ),
    );
  });

  test('Reset clears name, language and the welcome flag', () async {
    final container = await _container(prefs: {
      'settings.name': 'Baibhav',
      'settings.onboarded': true,
    });
    await container.read(settingsProvider.notifier).reset();
    expect(container.read(settingsProvider), const AppSettings());
  });

  test('Masked keys show only the start and the last four', () {
    expect(maskKey('AIzaSyABCDEFGHIJKLMNOP1234'), 'AIza••••••1234');
    expect(maskKey('short'), '••••');
  });

  test('Key warnings catch spaces, wrong prefix and short keys', () {
    expect(
        keyWarnings(AiService.gemini, 'AIzaSyABCDEFGHIJKLMNOPQRSTU'), isEmpty);
    // Newer Gemini keys start with "AQ".
    expect(
      keyWarnings(AiService.gemini, 'AQ.Ab8RN6ABCDEFGHIJKLMNOPQRSTUV'),
      isEmpty,
    );
    expect(keyWarnings(AiService.gemini, 'aq.ab8rn6abcdefghijklmnop'), isEmpty);
    expect(
      keyWarnings(AiService.gemini, 'xyzABCDEFGHIJKLMNOPQRSTU').single,
      allOf(contains('AIza'), contains('AQ')),
    );
    expect(keyWarnings(AiService.groq, 'gsk_abc def'), hasLength(2));
    expect(
      keyWarnings(AiService.groq, 'AIzaSyABCDEFGHIJKLMNOPQRSTU').single,
      contains('gsk_'),
    );
  });

  test('API keys go to the secret store and come back', () async {
    final secrets = MemorySecretStore();
    final container = await _container(secrets: secrets);
    await container.read(aiKeysProvider.future);
    final keys = container.read(aiKeysProvider.notifier);

    await keys.save(AiService.gemini, '  AIzaSyTESTKEY000000000000 ');
    expect(secrets.values['ai.key.gemini'], 'AIzaSyTESTKEY000000000000');
    expect(container.read(aiKeysProvider).value!.has(AiService.gemini), isTrue);
    expect(container.read(aiKeysProvider).value!.has(AiService.groq), isFalse);

    await keys.remove(AiService.gemini);
    expect(secrets.values.containsKey('ai.key.gemini'), isFalse);
    expect(container.read(aiKeysProvider).value!.any, isFalse);
  });

  test('Keys already on the phone are loaded at start', () async {
    final container = await _container(
      secrets: MemorySecretStore({'ai.key.groq': 'gsk_existing_key_1234567'}),
    );
    final keys = await container.read(aiKeysProvider.future);
    expect(keys.groq, 'gsk_existing_key_1234567');
    expect(keys.gemini, isNull);
  });
}
