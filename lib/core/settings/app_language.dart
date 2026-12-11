/// The language AURIX uses for greetings now, and for AI replies from
/// Days 19–20.
enum AppLanguage {
  english('en', 'English', 'Hello! How can I help?'),
  hindi('hi', 'हिन्दी', 'नमस्ते! मैं आपकी क्या मदद करूँ?'),
  hinglish('hinglish', 'Hinglish', 'Namaste! Main aapki kya madad karun?');

  const AppLanguage(this.code, this.label, this.sample);

  /// Stored value.
  final String code;

  /// Name shown in its own script.
  final String label;

  /// One line in that language, shown under the choice.
  final String sample;

  static AppLanguage fromCode(String? code) => AppLanguage.values.firstWhere(
        (l) => l.code == code,
        orElse: () => AppLanguage.english,
      );
}
