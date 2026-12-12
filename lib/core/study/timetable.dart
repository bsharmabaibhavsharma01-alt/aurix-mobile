import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings/settings_controller.dart';
import 'flashcards.dart' show studyClockProvider;

/// Short day names, Monday first (index 0 = Monday).
const weekdayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const weekdayLong = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// One class in the weekly school timetable.
@immutable
class ClassSlot {
  const ClassSlot({
    required this.id,
    required this.weekday,
    required this.start,
    required this.end,
    required this.subject,
  });

  final String id;

  /// 1 = Monday … 7 = Sunday, as in [DateTime.weekday].
  final int weekday;

  /// Minutes after midnight.
  final int start;
  final int end;
  final String subject;

  ClassSlot copyWith({int? weekday}) => ClassSlot(
        id: id,
        weekday: weekday ?? this.weekday,
        start: start,
        end: end,
        subject: subject,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'weekday': weekday,
        'start': start,
        'end': end,
        'subject': subject,
      };

  static ClassSlot? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'], w = j['weekday'], s = j['start'], e = j['end'];
    final subject = (j['subject'] as String? ?? '').trim();
    if (id is! String || w is! int || s is! int || e is! int) return null;
    if (w < 1 || w > 7 || s < 0 || e > 24 * 60 || e <= s || subject.isEmpty) {
      return null;
    }
    return ClassSlot(id: id, weekday: w, start: s, end: e, subject: subject);
  }
}

/// "9:40", "09:40", "2:30 pm", "14:05", "9" → minutes after midnight.
int? parseClock(String text) {
  final m = RegExp(r'^\s*(\d{1,2})(?:[:.](\d{2}))?\s*(am|pm|a\.m\.|p\.m\.)?\s*$',
          caseSensitive: false)
      .firstMatch(text);
  if (m == null) return null;
  var h = int.parse(m.group(1)!);
  final min = int.parse(m.group(2) ?? '0');
  final half = m.group(3)?.toLowerCase().replaceAll('.', '');
  if (min > 59) return null;
  if (half != null) {
    if (h < 1 || h > 12) return null;
    if (half == 'pm' && h != 12) h += 12;
    if (half == 'am' && h == 12) h = 0;
  } else if (h > 23) {
    return null;
  }
  return h * 60 + min;
}

/// 580 → "9:40 AM".
String clockText(int minutes) {
  final h = minutes ~/ 60, m = minutes % 60;
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '$h12:${m.toString().padLeft(2, '0')} ${h < 12 ? 'AM' : 'PM'}';
}

/// "today", "tomorrow" or "on Monday".
String classDayText(DateTime day, DateTime now) {
  final d = DateTime(day.year, day.month, day.day);
  final t = DateTime(now.year, now.month, now.day);
  final n = (d.difference(t).inHours / 24).round();
  if (n == 0) return 'today';
  if (n == 1) return 'tomorrow';
  return 'on ${weekdayLong[d.weekday - 1]}';
}

/// The classes on [weekday], earliest first.
List<ClassSlot> classesOn(List<ClassSlot> all, int weekday) =>
    [for (final c in all) if (c.weekday == weekday) c]
      ..sort((a, b) => a.start.compareTo(b.start));

/// The class going on at [now], if any.
ClassSlot? currentClass(List<ClassSlot> all, DateTime now) {
  final m = now.hour * 60 + now.minute;
  for (final c in classesOn(all, now.weekday)) {
    if (c.start <= m && m < c.end) return c;
  }
  return null;
}

/// The next class to start after [now], looking up to a week ahead,
/// with the day it falls on.
(ClassSlot, DateTime)? nextClass(List<ClassSlot> all, DateTime now) {
  if (all.isEmpty) return null;
  final m = now.hour * 60 + now.minute;
  for (var k = 0; k <= 7; k++) {
    final day = DateTime(now.year, now.month, now.day + k);
    for (final c in classesOn(all, day.weekday)) {
      if (k == 0 && c.start <= m) continue;
      return (c, day);
    }
  }
  return null;
}

/// Two classes on the same day whose times overlap.
bool clashes(ClassSlot a, ClassSlot b) =>
    a.id != b.id &&
    a.weekday == b.weekday &&
    a.start < b.end &&
    b.start < a.end;

final timetableProvider =
    NotifierProvider<TimetableController, List<ClassSlot>>(
        TimetableController.new);

/// The weekly timetable, kept in app storage.
class TimetableController extends Notifier<List<ClassSlot>> {
  static const key = 'timetable.v1';
  int _counter = 0;

  @override
  List<ClassSlot> build() {
    final raw = ref.watch(sharedPreferencesProvider).getString(key);
    if (raw == null) return const [];
    try {
      return (jsonDecode(raw) as List)
          .map(ClassSlot.fromJson)
          .whereType<ClassSlot>()
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _save() => ref.read(sharedPreferencesProvider).setString(
        key,
        jsonEncode([for (final c in state) c.toJson()]),
      );

  /// Adds a class. Returns null when the times are not valid.
  Future<ClassSlot?> add(String subject, int weekday, int start, int end) async {
    final clean = subject.trim();
    if (clean.isEmpty || end <= start || weekday < 1 || weekday > 7) {
      return null;
    }
    _counter++;
    final now = ref.read(studyClockProvider)();
    final c = ClassSlot(
      id: 'c${now.microsecondsSinceEpoch}$_counter',
      weekday: weekday,
      start: start,
      end: end,
      subject: clean.length > 40 ? clean.substring(0, 40) : clean,
    );
    state = [...state, c];
    await _save();
    return c;
  }

  Future<void> remove(String id) async {
    state = state.where((c) => c.id != id).toList();
    await _save();
  }

  /// Copies every class of [from] onto [to], skipping ones already there.
  /// Returns how many were added.
  Future<int> copyDay(int from, int to) async {
    if (from == to) return 0;
    final have = {
      for (final c in classesOn(state, to)) '${c.start}|${c.end}|${c.subject}',
    };
    var added = 0;
    for (final c in classesOn(state, from)) {
      if (have.contains('${c.start}|${c.end}|${c.subject}')) continue;
      await add(c.subject, to, c.start, c.end);
      added++;
    }
    return added;
  }
}

/// Which day a timetable question asks about, or null if it isn't one.
/// "kal ka timetable", "what classes do I have on monday", "next class".
int? timetableQuestionDay(String message, DateTime now) {
  final t = message.toLowerCase();
  final table = RegExp(r'\btime ?table\b').hasMatch(t);
  final classWord = RegExp(r'\b(class|classes|period|periods)\b').hasMatch(t);
  final when = RegExp(
          r'\b(kal|aaj|today|tomorrow|next|agla|agli|abhi|now|kaunsa|kaunse|kaunsi|school|monday|tuesday|wednesday|thursday|friday|saturday|sunday|somvar|mangalvar|budhvar|guruvar|shukravar|shanivar|ravivar)\b')
      .hasMatch(t);
  if (!table && !(classWord && when)) return null;
  if (RegExp(r'\b(tomorrow|kal)\b').hasMatch(t)) {
    return DateTime(now.year, now.month, now.day + 1).weekday;
  }
  const hindi = [
    'somvar',
    'mangalvar',
    'budhvar',
    'guruvar',
    'shukravar',
    'shanivar',
    'ravivar',
  ];
  for (var i = 0; i < 7; i++) {
    if (RegExp('\\b(${weekdayLong[i].toLowerCase()}|${hindi[i]})\\b')
        .hasMatch(t)) {
      return i + 1;
    }
  }
  return now.weekday;
}

/// "next class", "agla class kaunsa hai".
bool asksNextClass(String message) => RegExp(
        r'\b(next|agla|agli|abhi|now|current)\b.*\b(class|period)\b|\b(class|period)\b.*\b(next|agla|agli|abhi|now)\b')
    .hasMatch(message.toLowerCase());
