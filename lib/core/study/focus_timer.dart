import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../planner/reminders.dart';
import '../settings/settings_controller.dart';
import 'flashcards.dart';
import 'subject_time.dart';

enum FocusPhase { idle, focus, rest }

@immutable
class FocusState {
  const FocusState({
    this.phase = FocusPhase.idle,
    this.endsAt,
    this.pausedLeft,
    this.focusMinutes = 25,
    this.restMinutes = 5,
    this.sessionsToday = 0,
    this.minutesToday = 0,
    this.subject,
  });

  final FocusPhase phase;

  /// When the running phase ends; null while paused or idle.
  final DateTime? endsAt;

  /// Time left when paused.
  final Duration? pausedLeft;
  final int focusMinutes;
  final int restMinutes;
  final int sessionsToday;
  final int minutesToday;

  /// What this focus session is for ("Maths"), or null.
  final String? subject;

  bool get running => endsAt != null;
  bool get paused => pausedLeft != null;

  Duration left(DateTime now) {
    if (pausedLeft != null) return pausedLeft!;
    final end = endsAt;
    if (end == null) {
      return Duration(
        minutes: phase == FocusPhase.rest ? restMinutes : focusMinutes,
      );
    }
    final d = end.difference(now);
    return d.isNegative ? Duration.zero : d;
  }

  FocusState copyWith({
    FocusPhase? phase,
    DateTime? endsAt,
    bool clearEnd = false,
    Duration? pausedLeft,
    bool clearPaused = false,
    int? focusMinutes,
    int? restMinutes,
    int? sessionsToday,
    int? minutesToday,
    String? subject,
    bool clearSubject = false,
  }) =>
      FocusState(
        phase: phase ?? this.phase,
        endsAt: clearEnd ? null : (endsAt ?? this.endsAt),
        pausedLeft: clearPaused ? null : (pausedLeft ?? this.pausedLeft),
        focusMinutes: focusMinutes ?? this.focusMinutes,
        restMinutes: restMinutes ?? this.restMinutes,
        sessionsToday: sessionsToday ?? this.sessionsToday,
        minutesToday: minutesToday ?? this.minutesToday,
        subject: clearSubject ? null : (subject ?? this.subject),
      );
}

/// Id of the "time's up" notification.
const focusNotifyId = 990001;

final focusTimerProvider =
    NotifierProvider<FocusTimer, FocusState>(FocusTimer.new);

/// Pomodoro focus timer: focus, short rest, repeat. Counts today's focus
/// sessions and rings when time is up, even if AURIX is closed.
class FocusTimer extends Notifier<FocusState> {
  DateTime _now() => ref.read(studyClockProvider)();

  String _dayKey(String what) {
    final d = _now();
    return 'study.$what.${d.year}-${d.month}-${d.day}';
  }

  @override
  FocusState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return FocusState(
      focusMinutes: prefs.getInt('study.focusMinutes') ?? 25,
      restMinutes: prefs.getInt('study.restMinutes') ?? 5,
      sessionsToday: prefs.getInt(_dayKey('sessions')) ?? 0,
      minutesToday: prefs.getInt(_dayKey('minutes')) ?? 0,
      subject: prefs.getString('study.focusSubject'),
    );
  }

  /// Sets what the next focus sessions are for; null for none.
  Future<void> setSubject(String? subject) async {
    final clean = subject?.trim();
    final prefs = ref.read(sharedPreferencesProvider);
    if (clean == null || clean.isEmpty) {
      state = state.copyWith(clearSubject: true);
      await prefs.remove('study.focusSubject');
    } else {
      state = state.copyWith(subject: clean);
      await prefs.setString('study.focusSubject', clean);
    }
  }

  Future<void> setLengths({int? focus, int? rest}) async {
    if (state.running) return;
    state = state.copyWith(
      focusMinutes: focus,
      restMinutes: rest,
      clearPaused: true,
    );
    final prefs = ref.read(sharedPreferencesProvider);
    if (focus != null) await prefs.setInt('study.focusMinutes', focus);
    if (rest != null) await prefs.setInt('study.restMinutes', rest);
  }

  Future<void> start() async {
    final phase =
        state.phase == FocusPhase.idle ? FocusPhase.focus : state.phase;
    final left = state.pausedLeft ??
        Duration(
          minutes:
              phase == FocusPhase.rest ? state.restMinutes : state.focusMinutes,
        );
    final end = _now().add(left);
    state = state.copyWith(phase: phase, endsAt: end, clearPaused: true);
    final rings = ref.read(reminderSchedulerProvider);
    await rings.cancel(focusNotifyId);
    await rings.schedule(
      id: focusNotifyId,
      title: phase == FocusPhase.focus ? 'Focus time is up' : 'Break is over',
      body: phase == FocusPhase.focus
          ? 'Great work! Take a ${state.restMinutes}-minute break.'
          : 'Ready for the next focus session?',
      at: end,
    );
  }

  Future<void> pause() async {
    if (!state.running) return;
    state = state.copyWith(pausedLeft: state.left(_now()), clearEnd: true);
    await ref.read(reminderSchedulerProvider).cancel(focusNotifyId);
  }

  Future<void> reset() async {
    state = state.copyWith(
      phase: FocusPhase.idle,
      clearEnd: true,
      clearPaused: true,
    );
    await ref.read(reminderSchedulerProvider).cancel(focusNotifyId);
  }

  /// Skips to the next phase now.
  Future<void> skip() async {
    await ref.read(reminderSchedulerProvider).cancel(focusNotifyId);
    _advance(counted: false);
  }

  /// Called by the screen every second; moves on when time is up.
  void tick() {
    if (state.running && state.left(_now()) == Duration.zero) {
      _advance(counted: true);
    }
  }

  void _advance({required bool counted}) {
    if (state.phase == FocusPhase.focus && counted) {
      final sessions = state.sessionsToday + 1;
      final minutes = state.minutesToday + state.focusMinutes;
      final prefs = ref.read(sharedPreferencesProvider);
      prefs.setInt(_dayKey('sessions'), sessions);
      prefs.setInt(_dayKey('minutes'), minutes);
      final subject = state.subject;
      if (subject != null) {
        addSubjectMinutes(prefs, _now(), subject, state.focusMinutes);
      }
      state = state.copyWith(sessionsToday: sessions, minutesToday: minutes);
    }
    final next =
        state.phase == FocusPhase.focus ? FocusPhase.rest : FocusPhase.focus;
    state = state.copyWith(phase: next, clearEnd: true, clearPaused: true);
  }
}
