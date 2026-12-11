import '../../core/settings/app_language.dart';

/// Starter questions shown on an empty chat, in the chosen language.
const Map<AppLanguage, List<String>> chatSuggestions = {
  AppLanguage.english: [
    'Plan my study day for the preboards',
    'Explain GST in simple words',
    'Give me 3 YouTube Shorts ideas',
    'Motivate me to finish my work',
  ],
  AppLanguage.hindi: [
    'प्रीबोर्ड के लिए आज का पढ़ाई प्लान बनाओ',
    'GST आसान शब्दों में समझाओ',
    'YouTube Shorts के 3 आइडिया दो',
    'काम पूरा करने के लिए मुझे प्रेरित करो',
  ],
  AppLanguage.hinglish: [
    'Preboards ke liye aaj ka study plan banao',
    'GST simple shabdon mein samjhao',
    'YouTube Shorts ke 3 ideas do',
    'Kaam khatam karne ke liye motivate karo',
  ],
};

String emptyChatTitle(AppLanguage language, String firstName) {
  final name = firstName.isEmpty ? '' : ', $firstName';
  return switch (language) {
    AppLanguage.english => 'How can I help$name?',
    AppLanguage.hindi => 'मैं आपकी क्या मदद करूँ$name?',
    AppLanguage.hinglish => 'Kya madad karun$name?',
  };
}

String chatHint(AppLanguage language) => switch (language) {
      AppLanguage.english => 'Message AURIX…',
      AppLanguage.hindi => 'AURIX को लिखें…',
      AppLanguage.hinglish => 'AURIX ko likho…',
    };
