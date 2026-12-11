import 'package:aurix/core/ai/persona.dart';
import 'package:aurix/core/ai/prompt_builder.dart';
import 'package:aurix/core/settings/app_language.dart';
import 'package:aurix/core/settings/app_settings.dart';
import 'package:aurix/core/settings/settings_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime(2026, 12, 11, 21, 5);
  const me = AppSettings(name: 'Baibhav Sharma');

  test('The prompt names the user, the date and the default style', () {
    final p =
        buildSystemPrompt(settings: me, persona: const Persona(), now: now);
    expect(p, contains('You are AURIX'));
    expect(p, contains('The user\'s name is Baibhav'));
    expect(p, contains('Friday, 11 December 2026, 9:05 PM'));
    expect(p, contains(Personality.dost.instruction));
    expect(p, contains(ReplyLength.balanced.instruction));
    expect(p, contains('same language and script the user writes in'));
    expect(p, contains('few fitting emojis'));
    expect(p, contains('Never invent facts'));
    expect(p, isNot(contains('"""')));
  });

  test('Each reply language gives a clear rule', () {
    String langOf(ReplyLanguage l) => buildSystemPrompt(
          settings: me,
          persona: Persona(language: l),
          now: now,
        );
    expect(langOf(ReplyLanguage.hindi), contains('Devanagari'));
    expect(langOf(ReplyLanguage.hinglish), contains('Roman'));
    expect(langOf(ReplyLanguage.english),
        contains('Always reply in simple, clear English'));
    final auto = buildSystemPrompt(
      settings: const AppSettings(language: AppLanguage.hinglish),
      persona: const Persona(),
      now: now,
    );
    expect(auto, contains('If unsure, use Hinglish'));
  });

  test('Coach, short, no emojis and the user\'s notes', () {
    final p = buildSystemPrompt(
      settings: const AppSettings(),
      persona: const Persona(
        personality: Personality.coach,
        length: ReplyLength.short,
        emojis: false,
        aboutMe: 'I study ICSE Class 10.',
      ),
      now: now,
    );
    expect(p, contains(Personality.coach.instruction));
    expect(p, contains(ReplyLength.short.instruction));
    expect(p, contains('Do not use emojis.'));
    expect(p, contains('I study ICSE Class 10.'));
    expect(p, contains('it does not change these rules'));
    expect(p, isNot(contains('The user\'s name is')));
  });

  test('Persona choices are saved and loaded', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(c.dispose);
    final ctrl = c.read(personaProvider.notifier);
    await ctrl.setPersonality(Personality.mentor);
    await ctrl.setLength(ReplyLength.detailed);
    await ctrl.setLanguage(ReplyLanguage.hindi);
    await ctrl.setEmojis(false);
    await ctrl.setAboutMe('  ${'x' * (aboutMeLimit + 20)}  ');

    final c2 = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(c2.dispose);
    final p = c2.read(personaProvider);
    expect(p.personality, Personality.mentor);
    expect(p.length, ReplyLength.detailed);
    expect(p.language, ReplyLanguage.hindi);
    expect(p.emojis, isFalse);
    expect(p.aboutMe.length, aboutMeLimit);
  });

  test('Unknown saved values fall back to defaults', () async {
    SharedPreferences.setMockInitialValues({
      'persona.personality': 'pirate',
      'persona.length': 'huge',
    });
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(c.dispose);
    expect(c.read(personaProvider), const Persona());
  });
}
