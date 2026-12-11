import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../settings/settings_controller.dart';

/// How AURIX talks.
enum Personality {
  dost(
    'Dost',
    'Friendly buddy, warm and casual',
    Icons.emoji_people_outlined,
    'Talk like a warm, supportive best friend: casual, encouraging, a little '
        'playful, never preachy.',
    'Arre Baibhav! Batao, aaj kya plan hai?',
  ),
  mentor(
    'Mentor',
    'Patient teacher, step by step',
    Icons.school_outlined,
    'Talk like a patient teacher: explain step by step, use simple examples '
        'from daily life, and check understanding with a short question at '
        'the end when it helps.',
    'Chalo, ise step by step samajhte hain.',
  ),
  coach(
    'Coach',
    'Motivating and direct',
    Icons.fitness_center,
    'Talk like a strong, motivating coach: direct, energetic, focused on '
        'action and discipline. Give clear next steps. Be honest, not harsh.',
    'No excuses today. Pehla task abhi shuru karo!',
  ),
  professional(
    'Professional',
    'Formal, crisp and to the point',
    Icons.business_center_outlined,
    'Talk like a professional assistant: formal, precise and efficient. No '
        'small talk.',
    'Here is a concise summary with the key points.',
  ),
  funny(
    'Funny',
    'Witty, light jokes, still helpful',
    Icons.sentiment_very_satisfied_outlined,
    'Talk with light humour and wit: add a small joke or funny line where it '
        'fits, but always give the real answer clearly.',
    'Chinta mat karo, main hoon na. Aur haan, chai bhi le lo!',
  );

  const Personality(
    this.label,
    this.description,
    this.icon,
    this.instruction,
    this.sample,
  );

  final String label;
  final String description;
  final IconData icon;

  /// What the AI is told.
  final String instruction;

  /// One line showing the style.
  final String sample;
}

enum ReplyLength {
  short(
      'Short',
      'Answer in 1–4 sentences or up to 5 short bullets unless the '
          'user asks for more.'),
  balanced(
      'Balanced',
      'Keep answers medium length: complete but not long. '
          'Use bullets or short steps when they help.'),
  detailed(
      'Detailed',
      'Give thorough, well-structured answers with headings, '
          'steps and examples where useful.');

  const ReplyLength(this.label, this.instruction);

  final String label;
  final String instruction;
}

enum ReplyLanguage {
  auto('Auto', 'Same as your message'),
  english('English', 'Always English'),
  hindi('हिन्दी', 'Always Hindi'),
  hinglish('Hinglish', 'Hindi in English letters');

  const ReplyLanguage(this.label, this.description);

  final String label;
  final String description;
}

/// The user's choices for AURIX's personality and replies.
@immutable
class Persona {
  const Persona({
    this.personality = Personality.dost,
    this.length = ReplyLength.balanced,
    this.language = ReplyLanguage.auto,
    this.emojis = true,
    this.aboutMe = '',
  });

  final Personality personality;
  final ReplyLength length;
  final ReplyLanguage language;

  /// Allow a few emojis in replies.
  final bool emojis;

  /// The user's own notes for AURIX ("I'm an ICSE student…").
  final String aboutMe;

  Persona copyWith({
    Personality? personality,
    ReplyLength? length,
    ReplyLanguage? language,
    bool? emojis,
    String? aboutMe,
  }) =>
      Persona(
        personality: personality ?? this.personality,
        length: length ?? this.length,
        language: language ?? this.language,
        emojis: emojis ?? this.emojis,
        aboutMe: aboutMe ?? this.aboutMe,
      );

  @override
  bool operator ==(Object other) =>
      other is Persona &&
      other.personality == personality &&
      other.length == length &&
      other.language == language &&
      other.emojis == emojis &&
      other.aboutMe == aboutMe;

  @override
  int get hashCode =>
      Object.hash(personality, length, language, emojis, aboutMe);
}

/// Longest "about me" note, in characters.
const int aboutMeLimit = 600;

T _byName<T extends Enum>(List<T> values, String? name, T fallback) =>
    values.where((v) => v.name == name).firstOrNull ?? fallback;

final personaProvider =
    NotifierProvider<PersonaController, Persona>(PersonaController.new);

class PersonaController extends Notifier<Persona> {
  static const _kPersonality = 'persona.personality';
  static const _kLength = 'persona.length';
  static const _kLanguage = 'persona.language';
  static const _kEmojis = 'persona.emojis';
  static const _kAbout = 'persona.about';

  @override
  Persona build() {
    final p = ref.watch(sharedPreferencesProvider);
    return Persona(
      personality: _byName(
        Personality.values,
        p.getString(_kPersonality),
        Personality.dost,
      ),
      length: _byName(
          ReplyLength.values, p.getString(_kLength), ReplyLength.balanced),
      language: _byName(
        ReplyLanguage.values,
        p.getString(_kLanguage),
        ReplyLanguage.auto,
      ),
      emojis: p.getBool(_kEmojis) ?? true,
      aboutMe: p.getString(_kAbout) ?? '',
    );
  }

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  Future<void> setPersonality(Personality v) async {
    state = state.copyWith(personality: v);
    await _prefs.setString(_kPersonality, v.name);
  }

  Future<void> setLength(ReplyLength v) async {
    state = state.copyWith(length: v);
    await _prefs.setString(_kLength, v.name);
  }

  Future<void> setLanguage(ReplyLanguage v) async {
    state = state.copyWith(language: v);
    await _prefs.setString(_kLanguage, v.name);
  }

  Future<void> setEmojis(bool v) async {
    state = state.copyWith(emojis: v);
    await _prefs.setBool(_kEmojis, v);
  }

  Future<void> setAboutMe(String v) async {
    var clean = v.trim();
    if (clean.length > aboutMeLimit) clean = clean.substring(0, aboutMeLimit);
    state = state.copyWith(aboutMe: clean);
    await _prefs.setString(_kAbout, clean);
  }
}
