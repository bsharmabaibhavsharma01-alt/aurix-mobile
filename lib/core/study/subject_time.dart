import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'exams.dart';
import 'timetable.dart';

String _key(DateTime d) => 'study.subjects.${d.year}-${d.month}-${d.day}';

/// Focus minutes for each subject on [day].
Map<String, int> subjectMinutesOn(SharedPreferences prefs, DateTime day) {
  final raw = prefs.getString(_key(day));
  if (raw == null) return {};
  try {
    final j = jsonDecode(raw);
    if (j is! Map) return {};
    return {
      for (final e in j.entries)
        if (e.key is String && e.value is int && (e.value as int) > 0)
          e.key as String: e.value as int,
    };
  } catch (_) {
    return {};
  }
}

/// Adds [minutes] of focus on [subject] to [day]'s count.
Future<void> addSubjectMinutes(
  SharedPreferences prefs,
  DateTime day,
  String subject,
  int minutes,
) {
  final m = subjectMinutesOn(prefs, day);
  m[subject] = (m[subject] ?? 0) + minutes;
  return prefs.setString(_key(day), jsonEncode(m));
}

/// Focus minutes per subject over [days], most first.
List<(String, int)> subjectMinutes(
  SharedPreferences prefs,
  List<DateTime> days,
) {
  final total = <String, int>{};
  for (final d in days) {
    subjectMinutesOn(prefs, d).forEach((k, v) => total[k] = (total[k] ?? 0) + v);
  }
  return [for (final e in total.entries) (e.key, e.value)]
    ..sort((a, b) => b.$2 != a.$2 ? b.$2.compareTo(a.$2) : a.$1.compareTo(b.$1));
}

/// Subjects to pick from in the focus timer: coming exams first, then
/// timetable subjects, each once (case ignored).
List<String> studySubjects(
  List<Exam> exams,
  List<ClassSlot> timetable,
  DateTime today,
) {
  final seen = <String>{};
  final out = <String>[];
  void add(String s) {
    if (seen.add(s.toLowerCase())) out.add(s);
  }

  for (final e in upcomingExams(exams, today)) {
    add(e.subject);
  }
  for (final c in [...timetable]..sort((a, b) => a.subject.compareTo(b.subject))) {
    add(c.subject);
  }
  return out;
}

/// Exams in the next [withinDays] days whose subject got no focus time in
/// [studied], soonest first.
List<Exam> neglectedExams(
  List<Exam> exams,
  List<(String, int)> studied,
  DateTime today, {
  int withinDays = 14,
}) {
  final done = {for (final (s, m) in studied) if (m > 0) s.toLowerCase()};
  return [
    for (final e in upcomingExams(exams, today))
      if (daysUntil(e, today) <= withinDays &&
          !done.contains(e.subject.toLowerCase()))
        e,
  ];
}

/// "how much did I study", "kitna padha", "study time this week".
bool asksStudyTime(String message) => RegExp(
        r'\b(how much|kitna|kitni der|how long)\b.*\b(stud(y|ied)|padha|padhai|focus)\b|\bstudy time\b|\bfocus time\b')
    .hasMatch(message.toLowerCase());
