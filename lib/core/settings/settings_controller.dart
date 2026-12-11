import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_language.dart';
import 'app_settings.dart';

/// The phone's app storage. main.dart loads it before the app starts and
/// overrides this provider; tests use SharedPreferences.setMockInitialValues.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('Override sharedPreferencesProvider'),
);

/// Current settings. Changes are saved straight away.
final settingsProvider =
    NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

class SettingsController extends Notifier<AppSettings> {
  static const _kName = 'settings.name';
  static const _kLanguage = 'settings.language';
  static const _kOnboarded = 'settings.onboarded';

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  AppSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return AppSettings(
      name: prefs.getString(_kName) ?? '',
      language: AppLanguage.fromCode(prefs.getString(_kLanguage)),
      onboarded: prefs.getBool(_kOnboarded) ?? false,
    );
  }

  Future<void> setName(String name) async {
    final clean = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    final limited = clean.length > 40 ? clean.substring(0, 40) : clean;
    state = state.copyWith(name: limited);
    await _prefs.setString(_kName, limited);
  }

  Future<void> setLanguage(AppLanguage language) async {
    state = state.copyWith(language: language);
    await _prefs.setString(_kLanguage, language.code);
  }

  Future<void> completeOnboarding() async {
    state = state.copyWith(onboarded: true);
    await _prefs.setBool(_kOnboarded, true);
  }

  /// Back to first-run state (name, language, welcome). Keys are separate.
  Future<void> reset() async {
    await _prefs.remove(_kName);
    await _prefs.remove(_kLanguage);
    await _prefs.remove(_kOnboarded);
    state = const AppSettings();
  }
}
