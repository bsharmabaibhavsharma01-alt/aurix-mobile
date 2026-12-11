import 'dart:async';

import 'package:aurix/core/voice/voice.dart';
import 'package:flutter/foundation.dart';

/// A microphone the test controls.
class FakeVoiceInput implements VoiceInput {
  final List<String> locales = [];
  StreamController<HearEvent>? current;
  int stops = 0;
  int cancels = 0;

  /// Events sent automatically on each listen (then the stream closes).
  List<HearEvent>? script;

  @override
  Stream<HearEvent> listen(String localeId) {
    locales.add(localeId);
    final c = StreamController<HearEvent>();
    current = c;
    final s = script;
    if (s != null) {
      Future<void>(() async {
        for (final e in s) {
          c.add(e);
        }
        await c.close();
      });
    }
    return c.stream;
  }

  void say(String words) {
    current?.add(HearPartial(words));
    current?.add(HearFinal(words));
    current?.close();
  }

  @override
  Future<void> stop() async => stops++;

  @override
  Future<void> cancel() async => cancels++;
}

/// A speaker that records what it was asked to say.
class FakeVoiceOutput implements VoiceOutput {
  final List<(String, String)> spoken = [];
  final _speaking = ValueNotifier<bool>(false);
  int stops = 0;

  @override
  ValueListenable<bool> get speaking => _speaking;

  @override
  Future<void> speak(
    String text, {
    required String localeId,
    double rate = 0.5,
    double pitch = 1.0,
  }) async {
    spoken.add((speakableText(text), localeId));
    _speaking.value = true;
  }

  void finish() => _speaking.value = false;

  @override
  Future<void> stop() async {
    stops++;
    _speaking.value = false;
  }
}
