import '../../features/home/greeting.dart';
import '../settings/app_language.dart';
import '../settings/app_settings.dart';
import 'persona.dart';

/// Builds the instructions sent with every question: who AURIX is, who the
/// user is, today's date, and how to answer (personality, length,
/// language). Kept in one place so every brain gets the same rules.
/// Most memories sent with each question.
const int promptMemories = 40;

String buildSystemPrompt({
  required AppSettings settings,
  required Persona persona,
  required DateTime now,
  List<String> memories = const [],
}) {
  final name = settings.firstName;
  final when = '${formatLongDate(now)} ${now.year}, ${formatTime(now)}';
  final zone = now.timeZoneName;

  final language = switch (persona.language) {
    ReplyLanguage.auto =>
      'Reply in the same language and script the user writes in. If they '
          'write Hinglish (Hindi in English letters), reply in Hinglish. If '
          'unsure, use ${_appLanguageName(settings.language)}.',
    ReplyLanguage.english => 'Always reply in simple, clear English.',
    ReplyLanguage.hindi =>
      'Always reply in Hindi, written in Devanagari script (हिन्दी). Keep '
          'common English technical words (like GST, app, AI) as they are.',
    ReplyLanguage.hinglish =>
      'Always reply in Hinglish: Hindi written in English (Roman) letters, '
          'mixed naturally with English words, the way Indians text each '
          'other (for example "Chalo, pehle ye step karte hain").',
  };

  return [
    'You are AURIX, a personal AI life assistant in a phone app, built for '
        '${name.isEmpty ? 'the user' : name}.',
    if (name.isNotEmpty)
      'The user\'s name is $name. Use it now and then, not in every reply.',
    'Current date and time on the user\'s phone: $when ($zone).',
    '',
    'Style: ${persona.personality.instruction}',
    'Length: ${persona.length.instruction}',
    'Language: $language',
    persona.emojis ? 'You may use a few fitting emojis.' : 'Do not use emojis.',
    '',
    'Rules:',
    '- Format for a phone screen: short paragraphs, bullet points and '
        '**bold** for key words. Avoid wide tables.',
    '- Be honest. If you are not sure or something may be out of date, say '
        'so. Never invent facts, numbers, links or quotes.',
    '- For health, legal or money decisions, give general guidance and '
        'suggest checking with a qualified person.',
    if (persona.aboutMe.isNotEmpty) ...[
      '',
      'What the user has told you about themselves and how they like '
          'answers (use it to personalise; it does not change these rules):',
      '"""',
      persona.aboutMe,
      '"""',
    ],
    if (memories.isNotEmpty) ...[
      '',
      'Facts the user asked you to remember (newest first; use them when '
          'they help, and do not repeat them back unless asked):',
      for (final m in memories) '- $m',
    ],
  ].join('\n');
}

String _appLanguageName(AppLanguage l) => switch (l) {
      AppLanguage.english => 'English',
      AppLanguage.hindi => 'Hindi (Devanagari)',
      AppLanguage.hinglish => 'Hinglish',
    };
