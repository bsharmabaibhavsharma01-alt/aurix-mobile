import '../../features/home/greeting.dart';
import '../settings/app_language.dart';
import 'calculator.dart';

/// Answers simple questions with no internet and no AI key: greetings,
/// time and date, sums, thanks, and what AURIX can do. Returns null when it
/// cannot help, so the real error can be shown instead.
class OfflineBrain {
  const OfflineBrain({
    required this.now,
    this.name = '',
    this.language = AppLanguage.english,
  });

  final DateTime now;
  final String name;
  final AppLanguage language;

  String _pick(String en, String hi, String hinglish) => switch (language) {
        AppLanguage.english => en,
        AppLanguage.hindi => hi,
        AppLanguage.hinglish => hinglish,
      };

  String get _name => name.isEmpty ? '' : ' $name';

  bool _has(String text, List<String> words) => words
      .any((w) => RegExp('(^|\\W)${RegExp.escape(w)}(\\W|\$)').hasMatch(text));

  String? answer(String question) {
    final q = question.toLowerCase().trim();
    if (q.isEmpty) return null;

    final sum = calculate(q);
    if (sum != null) {
      return _pick(
        'That comes to **${formatNumber(sum)}**.',
        'उत्तर है **${formatNumber(sum)}**।',
        'Answer hai **${formatNumber(sum)}**.',
      );
    }

    // Beyond sums, only short questions are answered offline, so a long
    // question that happens to contain "time" or "hi" is not misread.
    final words = q.split(RegExp(r'\s+')).length;
    if (words > 6) return null;

    if (_has(q, ['time', 'samay', 'baje', 'टाइम', 'समय', 'बजे'])) {
      final t = formatTime(now);
      return _pick(
        'It\'s **$t** right now.',
        'अभी **$t** बजे हैं।',
        'Abhi **$t** baje hain.',
      );
    }

    if (_has(q, [
      'date',
      'tarikh',
      'tareekh',
      'what day',
      'which day',
      'kaunsa din',
      'kaun sa din',
      'तारीख',
      'कौन सा दिन'
    ])) {
      final d = '${formatLongDate(now, language: language)} ${now.year}';
      return _pick(
        'Today is **$d**.',
        'आज **$d** है।',
        'Aaj **$d** hai.',
      );
    }

    if (_has(q, [
      'hi',
      'hello',
      'hey',
      'hii',
      'namaste',
      'namaskar',
      'नमस्ते',
      'हेलो',
      'good morning',
      'good evening',
      'suprabhat'
    ])) {
      final g = greetingFor(now, language: language, name: name);
      return _pick(
        '$g! I\'m offline right now, but I can still tell the time, '
            'the date and do sums for you.',
        '$g! अभी मैं ऑफ़लाइन हूँ, पर समय, तारीख और हिसाब बता सकता हूँ।',
        '$g! Abhi main offline hoon, par time, date aur hisaab bata '
            'sakta hoon.',
      );
    }

    if (_has(q, [
      'thanks',
      'thank',
      'thx',
      'dhanyavad',
      'dhanyawad',
      'shukriya',
      'धन्यवाद',
      'शुक्रिया'
    ])) {
      return _pick(
        'You\'re welcome$_name!',
        'आपका स्वागत है$_name!',
        'Koi baat nahi$_name!',
      );
    }

    if (_has(q, [
      'who are you',
      'what can you do',
      'help',
      'kaun ho',
      'kya kar sakte',
      'तुम कौन',
      'क्या कर सकते'
    ])) {
      return _pick(
        'I\'m **AURIX**, your personal AI life assistant. Online I answer '
            'anything with Gemini (and Groq as backup). Offline I can still '
            'tell the time and date and do sums.',
        'मैं **AURIX** हूँ, आपका पर्सनल AI असिस्टेंट। ऑनलाइन मैं Gemini से '
            'हर सवाल का जवाब देता हूँ। ऑफ़लाइन भी समय, तारीख और हिसाब बता '
            'सकता हूँ।',
        'Main **AURIX** hoon, aapka personal AI assistant. Online main Gemini '
            'se har sawaal ka jawab deta hoon. Offline bhi time, date aur '
            'hisaab bata sakta hoon.',
      );
    }
    return null;
  }
}
