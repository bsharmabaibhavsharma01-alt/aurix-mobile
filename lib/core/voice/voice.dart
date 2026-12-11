import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../features/chat/widgets/markdown_lite.dart';
import '../settings/app_language.dart';
import '../settings/settings_controller.dart';

/// Which language AURIX listens and speaks in.
enum VoiceLanguage {
  auto('Auto', 'Follows your app language'),
  englishIndia('English', 'English (India)'),
  hindi('हिन्दी', 'Hindi (India)');

  const VoiceLanguage(this.label, this.description);

  final String label;
  final String description;

  /// Locale for speech recognition and speech ("en-IN", "hi-IN").
  String localeFor(AppLanguage app) => switch (this) {
        VoiceLanguage.englishIndia => 'en-IN',
        VoiceLanguage.hindi => 'hi-IN',
        VoiceLanguage.auto => app == AppLanguage.hindi ? 'hi-IN' : 'en-IN',
      };
}

/// The user's voice choices.
@immutable
class VoiceSettings {
  const VoiceSettings({
    this.language = VoiceLanguage.auto,
    this.autoSend = true,
    this.readAloud = false,
    this.rate = 0.5,
    this.pitch = 1.0,
  });

  final VoiceLanguage language;

  /// Send what was heard as soon as you stop talking.
  final bool autoSend;

  /// Speak every AURIX answer aloud.
  final bool readAloud;

  /// Speaking speed (0.3 slow … 0.7 fast) and pitch (0.7 … 1.3).
  final double rate;
  final double pitch;

  VoiceSettings copyWith({
    VoiceLanguage? language,
    bool? autoSend,
    bool? readAloud,
    double? rate,
    double? pitch,
  }) =>
      VoiceSettings(
        language: language ?? this.language,
        autoSend: autoSend ?? this.autoSend,
        readAloud: readAloud ?? this.readAloud,
        rate: rate ?? this.rate,
        pitch: pitch ?? this.pitch,
      );

  @override
  bool operator ==(Object other) =>
      other is VoiceSettings &&
      other.language == language &&
      other.autoSend == autoSend &&
      other.readAloud == readAloud &&
      other.rate == rate &&
      other.pitch == pitch;

  @override
  int get hashCode => Object.hash(language, autoSend, readAloud, rate, pitch);
}

final voiceSettingsProvider =
    NotifierProvider<VoiceSettingsController, VoiceSettings>(
  VoiceSettingsController.new,
);

class VoiceSettingsController extends Notifier<VoiceSettings> {
  static const _kLang = 'voice.language';
  static const _kAuto = 'voice.autoSend';
  static const _kRead = 'voice.readAloud';
  static const _kRate = 'voice.rate';
  static const _kPitch = 'voice.pitch';

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  VoiceSettings build() {
    final p = ref.watch(sharedPreferencesProvider);
    return VoiceSettings(
      language: VoiceLanguage.values
              .where((v) => v.name == p.getString(_kLang))
              .firstOrNull ??
          VoiceLanguage.auto,
      autoSend: p.getBool(_kAuto) ?? true,
      readAloud: p.getBool(_kRead) ?? false,
      rate: (p.getDouble(_kRate) ?? 0.5).clamp(0.3, 0.7).toDouble(),
      pitch: (p.getDouble(_kPitch) ?? 1.0).clamp(0.7, 1.3).toDouble(),
    );
  }

  Future<void> setLanguage(VoiceLanguage v) async {
    state = state.copyWith(language: v);
    await _prefs.setString(_kLang, v.name);
  }

  Future<void> setAutoSend(bool v) async {
    state = state.copyWith(autoSend: v);
    await _prefs.setBool(_kAuto, v);
  }

  Future<void> setReadAloud(bool v) async {
    state = state.copyWith(readAloud: v);
    await _prefs.setBool(_kRead, v);
  }

  Future<void> setRate(double v) async {
    state = state.copyWith(rate: v.clamp(0.3, 0.7).toDouble());
    await _prefs.setDouble(_kRate, state.rate);
  }

  Future<void> setPitch(double v) async {
    state = state.copyWith(pitch: v.clamp(0.7, 1.3).toDouble());
    await _prefs.setDouble(_kPitch, state.pitch);
  }
}

/// What happens while AURIX listens.
sealed class HearEvent {
  const HearEvent();
}

/// Words heard so far (may still change).
class HearPartial extends HearEvent {
  const HearPartial(this.text);

  final String text;
}

/// The final words, when you stop talking.
class HearFinal extends HearEvent {
  const HearFinal(this.text);

  final String text;
}

/// How loud the voice is, 0 to 1, for the animation.
class HearLevel extends HearEvent {
  const HearLevel(this.level);

  final double level;
}

enum HearProblem { noPermission, unavailable, noSpeech, other }

class HearError extends HearEvent {
  const HearError(this.problem, this.message);

  final HearProblem problem;
  final String message;
}

/// Speech to text: the microphone.
abstract interface class VoiceInput {
  /// Starts listening; the stream ends after a final result or an error.
  Stream<HearEvent> listen(String localeId);
  Future<void> stop();
  Future<void> cancel();
}

/// Text to speech: the speaker.
abstract interface class VoiceOutput {
  Future<void> speak(
    String text, {
    required String localeId,
    double rate = 0.5,
    double pitch = 1.0,
  });
  Future<void> stop();

  /// True while speaking.
  ValueListenable<bool> get speaking;
}

/// Uses the phone's speech recognition (Google on Android, Apple on iPhone).
class DeviceVoiceInput implements VoiceInput {
  final SpeechToText _stt = SpeechToText();
  StreamController<HearEvent>? _events;
  bool _ready = false;
  String _lastWords = '';

  HearError _errorFor(String code) {
    if (code.contains('permission')) {
      return const HearError(
        HearProblem.noPermission,
        'AURIX needs the microphone. Allow it in the phone\'s Settings → '
        'Apps → AURIX → Permissions.',
      );
    }
    if (code.contains('no_match') || code.contains('speech_timeout')) {
      return const HearError(
        HearProblem.noSpeech,
        'I did not hear anything. Tap the mic and try again.',
      );
    }
    return HearError(HearProblem.other, 'Voice input stopped ($code).');
  }

  void _finish([HearEvent? last]) {
    final events = _events;
    _events = null;
    if (events == null) return;
    if (last != null) events.add(last);
    events.close();
  }

  @override
  Stream<HearEvent> listen(String localeId) {
    _finish();
    final events = StreamController<HearEvent>();
    _events = events;
    _lastWords = '';
    () async {
      try {
        if (!_ready) {
          _ready = await _stt.initialize(
            onError: (SpeechRecognitionError e) =>
                _finish(_errorFor(e.errorMsg)),
            onStatus: (status) {
              if (status == SpeechToText.doneStatus && _events != null) {
                _finish(
                  _lastWords.isEmpty
                      ? _errorFor('no_match')
                      : HearFinal(_lastWords),
                );
              }
            },
          );
        }
        if (!_ready) {
          _finish(
            const HearError(
              HearProblem.unavailable,
              'Voice input is not available. On Android it needs the Google '
              'app and microphone permission.',
            ),
          );
          return;
        }
        await _stt.listen(
          onResult: (SpeechRecognitionResult r) {
            _lastWords = r.recognizedWords;
            if (r.finalResult) {
              _finish(HearFinal(r.recognizedWords));
            } else {
              _events?.add(HearPartial(r.recognizedWords));
            }
          },
          onSoundLevelChange: (level) {
            // Android gives about -2..10 dB; iPhone 0..1. Map to 0..1.
            final v = level > 1 ? (level + 2) / 12 : level;
            _events?.add(HearLevel(v.clamp(0.0, 1.0).toDouble()));
          },
          listenOptions: SpeechListenOptions(
            localeId: localeId,
            partialResults: true,
            cancelOnError: true,
            listenMode: ListenMode.dictation,
            pauseFor: const Duration(seconds: 3),
            listenFor: const Duration(seconds: 60),
          ),
        );
      } catch (e) {
        _finish(_errorFor('$e'));
      }
    }();
    return events.stream;
  }

  @override
  Future<void> stop() => _stt.stop();

  @override
  Future<void> cancel() async {
    await _stt.cancel();
    _finish();
  }
}

/// Cleans an answer for speaking: no Markdown signs, no emojis, no links.
String speakableText(String markdown) {
  var t = plainText(markdown)
      .replaceAll(RegExp(r'https?://\S+'), '')
      .replaceAll('•', '')
      .replaceAll(
        RegExp(r'[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}\u{FE0F}]',
            unicode: true),
        '',
      );
  t = t.replaceAll(RegExp(r'[ \t]+'), ' ');
  return t.trim();
}

/// Uses the phone's text-to-speech voices.
class DeviceVoiceOutput implements VoiceOutput {
  DeviceVoiceOutput() {
    _tts.setStartHandler(() => _speaking.value = true);
    _tts.setCompletionHandler(() => _speaking.value = false);
    _tts.setCancelHandler(() => _speaking.value = false);
    _tts.setErrorHandler((_) => _speaking.value = false);
  }

  final FlutterTts _tts = FlutterTts();
  final _speaking = ValueNotifier<bool>(false);

  @override
  ValueListenable<bool> get speaking => _speaking;

  @override
  Future<void> speak(
    String text, {
    required String localeId,
    double rate = 0.5,
    double pitch = 1.0,
  }) async {
    final clean = speakableText(text);
    if (clean.isEmpty) return;
    await _tts.stop();
    await _tts.setLanguage(localeId);
    await _tts.setSpeechRate(rate);
    await _tts.setPitch(pitch);
    _speaking.value = true;
    await _tts.awaitSpeakCompletion(true);
    await _tts.speak(clean);
    _speaking.value = false;
  }

  @override
  Future<void> stop() async {
    await _tts.stop();
    _speaking.value = false;
  }
}

final voiceInputProvider = Provider<VoiceInput>((ref) => DeviceVoiceInput());

final voiceOutputProvider = Provider<VoiceOutput>((ref) {
  final out = DeviceVoiceOutput();
  ref.onDispose(out.stop);
  return out;
});

/// The locale to listen and speak in now.
final voiceLocaleProvider = Provider<String>((ref) {
  final voice = ref.watch(voiceSettingsProvider);
  final app = ref.watch(settingsProvider).language;
  return voice.language.localeFor(app);
});

/// True while the hands-free voice mode screen is open, so Chat does not
/// read the same answer aloud a second time.
final voiceModeActiveProvider =
    NotifierProvider<VoiceModeActive, bool>(VoiceModeActive.new);

class VoiceModeActive extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) {
    if (ref.mounted) state = value;
  }
}
