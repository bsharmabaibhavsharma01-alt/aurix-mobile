import 'package:flutter/foundation.dart';

import 'app_language.dart';

/// Everyday settings, kept in plain app storage (nothing secret here;
/// API keys live in SecretStore).
@immutable
class AppSettings {
  const AppSettings({
    this.name = '',
    this.language = AppLanguage.english,
    this.onboarded = false,
  });

  /// What AURIX calls the user. Empty means "not set".
  final String name;
  final AppLanguage language;

  /// The first-run welcome has been completed or skipped.
  final bool onboarded;

  /// First name only, for greetings ("Baibhav Sharma" -> "Baibhav").
  String get firstName {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  AppSettings copyWith({
    String? name,
    AppLanguage? language,
    bool? onboarded,
  }) =>
      AppSettings(
        name: name ?? this.name,
        language: language ?? this.language,
        onboarded: onboarded ?? this.onboarded,
      );

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.name == name &&
      other.language == language &&
      other.onboarded == onboarded;

  @override
  int get hashCode => Object.hash(name, language, onboarded);
}
