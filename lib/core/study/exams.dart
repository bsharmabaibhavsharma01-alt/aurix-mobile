import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../planner/planner.dart';
import '../settings/settings_controller.dart';
import 'flashcards.dart' show studyClockProvider;

/// An exam paper on a date.
@immutable
class Exam {
  const Exam({required this.id, required this.subject, required this.date});

  final String id;
  final String subject;

  /// The day of the exam (time ignored).
  final DateTime date;

  DateTime get day => DateTime(date.year, date.month, date.day);

  Map<String, Object?> toJson() =>
      {'id': id, 'subject': subject, 'date': day.toIso8601String()};

  static Exam? fromJson(Object? j) {
    if (j is! Map) return null;
    final date = DateTime.tryParse(j['date'] as String? ?? '');
    final subject = (j['subject'] as String? ?? '').trim();
    final id = j['id'] as String?;
    if (date == null || subject.isEmpty || id == null) return null;
    return Exam(id: id, subject: subject, date: date);
  }
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// Whole days from [today] to the exam (0 = today).
int daysUntil(Exam e, DateTime today) =>
    (e.day.difference(_day(today)).inHours / 24).round();

/// "today", "tomorrow", "in 23 days".
String whenExam(Exam e, DateTime today) {
  final n = daysUntil(e, today);
  if (n == 0) return 'today';
  if (n == 1) return 'tomorrow';
  return 'in $n days';
}

/// Exams from today on, soonest first.
List<Exam> upcomingExams(List<Exam> all, DateTime today) =>
    [for (final e in all) if (daysUntil(e, today) >= 0) e]
      ..sort((a, b) => a.day.compareTo(b.day));

/// A day-by-day revision plan up to the last exam: the day before an exam
/// is for that subject alone; other days take the [perDay] nearest
/// subjects, taking turns so each gets time. Exam days are left free.
List<(DateTime, String)> revisionPlan(
  List<Exam> exams,
  DateTime today, {
  int perDay = 2,
}) {
  final coming = upcomingExams(exams, today);
  if (coming.isEmpty) return const [];
  final plan = <(DateTime, String)>[];
  final start = _day(today);
  final last = coming.last.day;
  var turn = 0;
  for (var d = start; d.isBefore(last); d = DateTime(d.year, d.month, d.day + 1)) {
    if (coming.any((e) => e.day == d)) continue; // exam day
    final tomorrow = DateTime(d.year, d.month, d.day + 1);
    final next = coming.where((e) => e.day == tomorrow).toList();
    if (next.isNotEmpty) {
      for (final e in next) {
        plan.add((d, e.subject));
      }
      continue;
    }
    final left = [for (final e in coming) if (e.day.isAfter(d)) e];
    if (left.isEmpty) break;
    // Nearer exams first, but rotate so later ones are not forgotten.
    final pool = left.take(perDay + 1).toList();
    for (var k = 0; k < perDay && k < pool.length; k++) {
      plan.add((d, pool[(turn + k) % pool.length].subject));
    }
    turn++;
  }
  return plan;
}

/// Notes that tie a Planner reminder to an exam.
String examReminderNote(String examId) => 'Exam reminder · $examId';

final examsProvider =
    NotifierProvider<ExamsController, List<Exam>>(ExamsController.new);

/// Exams, kept in app storage.
class ExamsController extends Notifier<List<Exam>> {
  static const _key = 'exams.v1';
  int _counter = 0;

  @override
  List<Exam> build() {
    final raw = ref.watch(sharedPreferencesProvider).getString(_key);
    if (raw == null) return const [];
    try {
      return (jsonDecode(raw) as List)
          .map(Exam.fromJson)
          .whereType<Exam>()
          .toList()
        ..sort((a, b) => a.day.compareTo(b.day));
    } catch (_) {
      return const [];
    }
  }

  Future<void> _save() => ref.read(sharedPreferencesProvider).setString(
        _key,
        jsonEncode([for (final e in state) e.toJson()]),
      );

  Future<Exam> add(String subject, DateTime date) async {
    _counter++;
    final now = ref.read(studyClockProvider)();
    final clean = subject.trim();
    final e = Exam(
      id: 'e${now.microsecondsSinceEpoch}$_counter',
      subject: clean.length > 40 ? clean.substring(0, 40) : clean,
      date: _day(date),
    );
    state = [...state, e]..sort((a, b) => a.day.compareTo(b.day));
    await _save();
    return e;
  }

  Future<void> remove(String id) async {
    state = state.where((e) => e.id != id).toList();
    await _save();
    // Its reminders go too.
    final planner = ref.read(plannerProvider.notifier);
    await planner.ready();
    for (final i in [...ref.read(plannerProvider)]) {
      if (i.notes == examReminderNote(id)) await planner.remove(i.id);
    }
  }

  /// Adds reminders for [exam]: 8 PM a week before and 8 PM the evening
  /// before, skipping times already past or already set. Returns how many
  /// were added.
  Future<int> addReminders(Exam exam) async {
    final now = ref.read(studyClockProvider)();
    final planner = ref.read(plannerProvider.notifier);
    await planner.ready();
    final have = {
      for (final i in ref.read(plannerProvider))
        if (i.notes == examReminderNote(exam.id)) i.due,
    };
    var added = 0;
    for (final (daysBefore, title) in [
      (7, '${exam.subject} exam in a week'),
      (1, '${exam.subject} exam tomorrow'),
    ]) {
      final at = DateTime(
          exam.day.year, exam.day.month, exam.day.day - daysBefore, 20);
      if (!at.isAfter(now) || have.contains(at)) continue;
      await planner.add(planner.draft(
        title,
        kind: PlanKind.reminder,
        due: at,
        hasTime: true,
        notes: examReminderNote(exam.id),
      ));
      added++;
    }
    return added;
  }

  /// Adds the revision plan to Planner as tasks ("Revise English"),
  /// skipping any already there. Returns how many were added.
  Future<int> addPlanToPlanner() async {
    final today = ref.read(studyClockProvider)();
    final plan = revisionPlan(state, today);
    final planner = ref.read(plannerProvider.notifier);
    await planner.ready();
    final have = {
      for (final i in ref.read(plannerProvider))
        if (i.due != null) '${_day(i.due!)}|${i.title}',
    };
    var added = 0;
    for (final (day, subject) in plan) {
      final title = 'Revise $subject';
      if (have.contains('$day|$title')) continue;
      await planner.add(planner.draft(title, due: day, notes: 'Revision plan'));
      have.add('$day|$title');
      added++;
    }
    return added;
  }
}

/// "next exam kab hai", "when is my next exam", "my exams".
bool isExamQuestion(String message) {
  final t = message.toLowerCase();
  return RegExp(r'\b(exams?|paper|pariksha)\b').hasMatch(t) &&
      RegExp(r'\b(kab|when|next|agla|agli|kitne din|how many days|my exams|mere exams|list)\b')
          .hasMatch(t);
}
