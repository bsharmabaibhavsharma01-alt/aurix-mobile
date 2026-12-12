import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings/settings_controller.dart';
import 'flashcards.dart' show studyClockProvider;

/// One test result: marks got out of the total.
@immutable
class TestMark {
  const TestMark({
    required this.id,
    required this.subject,
    required this.got,
    required this.outOf,
    required this.date,
    this.name = '',
  });

  final String id;
  final String subject;
  final double got;
  final double outOf;
  final DateTime date;

  /// "Unit test 2", or ''.
  final String name;

  double get percent => outOf <= 0 ? 0 : got * 100 / outOf;

  Map<String, Object?> toJson() => {
        'id': id,
        'subject': subject,
        'got': got,
        'outOf': outOf,
        'date': date.toIso8601String(),
        if (name.isNotEmpty) 'name': name,
      };

  static TestMark? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'], got = j['got'], outOf = j['outOf'];
    final subject = (j['subject'] as String? ?? '').trim();
    final date = DateTime.tryParse(j['date'] as String? ?? '');
    if (id is! String || got is! num || outOf is! num || date == null) {
      return null;
    }
    if (subject.isEmpty || outOf <= 0 || got < 0 || got > outOf) return null;
    return TestMark(
      id: id,
      subject: subject,
      got: got.toDouble(),
      outOf: outOf.toDouble(),
      date: date,
      name: j['name'] as String? ?? '',
    );
  }
}

/// 42.0 → "42", 42.5 → "42.5".
String marksNumber(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

/// 87.456 → "87.5%".
String percentText(double p) => '${p.toStringAsFixed(1)}%';

/// Average percent for each subject (total got / total out of), highest
/// first.
List<(String, double, int)> subjectAverages(List<TestMark> all) {
  final got = <String, double>{}, out = <String, double>{}, n = <String, int>{};
  final names = <String, String>{};
  for (final m in all) {
    final k = m.subject.toLowerCase();
    names.putIfAbsent(k, () => m.subject);
    got[k] = (got[k] ?? 0) + m.got;
    out[k] = (out[k] ?? 0) + m.outOf;
    n[k] = (n[k] ?? 0) + 1;
  }
  return [
    for (final k in got.keys) (names[k]!, got[k]! * 100 / out[k]!, n[k]!),
  ]..sort((a, b) => b.$2.compareTo(a.$2));
}

/// The average of the subject averages, so each subject counts the same
/// (as in a report card). Null with no marks.
double? overallPercent(List<TestMark> all) {
  final subs = subjectAverages(all);
  if (subs.isEmpty) return null;
  return subs.fold<double>(0, (a, s) => a + s.$2) / subs.length;
}

/// Whether the latest test in [subject] went up or down from the one
/// before: +ve better, -ve worse, null with fewer than two.
double? subjectTrend(List<TestMark> all, String subject) {
  final mine = [
    for (final m in all)
      if (m.subject.toLowerCase() == subject.toLowerCase()) m,
  ]..sort((a, b) => a.date.compareTo(b.date));
  if (mine.length < 2) return null;
  return mine.last.percent - mine[mine.length - 2].percent;
}

final marksProvider =
    NotifierProvider<MarksController, List<TestMark>>(MarksController.new);

/// The percent the user aims for (default 90).
final marksTargetProvider =
    NotifierProvider<MarksTarget, int>(MarksTarget.new);

class MarksTarget extends Notifier<int> {
  static const key = 'marks.target';

  @override
  int build() => ref.watch(sharedPreferencesProvider).getInt(key) ?? 90;

  Future<void> set(int percent) async {
    state = percent.clamp(33, 100);
    await ref.read(sharedPreferencesProvider).setInt(key, state);
  }
}

/// Test marks, kept in app storage, newest first.
class MarksController extends Notifier<List<TestMark>> {
  static const key = 'marks.v1';
  int _counter = 0;

  @override
  List<TestMark> build() {
    final raw = ref.watch(sharedPreferencesProvider).getString(key);
    if (raw == null) return const [];
    try {
      return (jsonDecode(raw) as List)
          .map(TestMark.fromJson)
          .whereType<TestMark>()
          .toList()
        ..sort((a, b) => b.date.compareTo(a.date));
    } catch (_) {
      return const [];
    }
  }

  Future<void> _save() => ref.read(sharedPreferencesProvider).setString(
        key,
        jsonEncode([for (final m in state) m.toJson()]),
      );

  /// Adds a result. Returns null when the numbers don't make sense.
  Future<TestMark?> add(
    String subject,
    double got,
    double outOf, {
    DateTime? date,
    String name = '',
  }) async {
    final clean = subject.trim();
    if (clean.isEmpty || outOf <= 0 || got < 0 || got > outOf) return null;
    _counter++;
    final now = ref.read(studyClockProvider)();
    final m = TestMark(
      id: 'm${now.microsecondsSinceEpoch}$_counter',
      subject: clean.length > 40 ? clean.substring(0, 40) : clean,
      got: got,
      outOf: outOf,
      date: date ?? now,
      name: name.trim().length > 40 ? name.trim().substring(0, 40) : name.trim(),
    );
    state = [m, ...state]..sort((a, b) => b.date.compareTo(a.date));
    await _save();
    return m;
  }

  Future<void> remove(String id) async {
    state = state.where((m) => m.id != id).toList();
    await _save();
  }
}

/// "maths mein 42/50 aaye", "got 18 out of 20 in English",
/// "science test 35/40". Null when it isn't a result.
(String, double, double)? parseMarks(String message, List<String> subjects) {
  final t = message.trim();
  final m = RegExp(
          r'(\d+(?:\.\d+)?)\s*(?:/|out of|outof|me se|mein se|में से)\s*(\d+(?:\.\d+)?)',
          caseSensitive: false)
      .firstMatch(t);
  if (m == null) return null;
  if (!RegExp(
          r'\b(marks?|got|scored|score|aaye|aya|aayi|mile|mila|test|exam|paper|number|nambar)\b|आए|मिले',
          caseSensitive: false)
      .hasMatch(t)) {
    return null;
  }
  final got = double.parse(m.group(1)!), outOf = double.parse(m.group(2)!);
  if (outOf <= 0 || got > outOf) return null;
  final lower = t.toLowerCase();
  for (final s in [...subjects]..sort((a, b) => b.length.compareTo(a.length))) {
    if (RegExp('\\b${RegExp.escape(s.toLowerCase())}\\b').hasMatch(lower)) {
      return (s, got, outOf);
    }
  }
  const common = [
    'maths',
    'math',
    'english',
    'hindi',
    'science',
    'physics',
    'chemistry',
    'biology',
    'history',
    'geography',
    'civics',
    'computer',
    'economics',
    'commerce',
    'accounts',
    'sanskrit',
    'odia',
    'evs',
  ];
  for (final s in common) {
    if (RegExp('\\b$s\\b').hasMatch(lower)) {
      final name = s == 'math' ? 'Maths' : s == 'evs' ? 'EVS' : s[0].toUpperCase() + s.substring(1);
      return (name, got, outOf);
    }
  }
  return null;
}

/// "mera average kya hai", "how are my marks", "report card".
bool asksMarks(String message) => RegExp(
        r'\b(my marks|mere marks|marks kaise|average|report card|percentage|percent kitna|kitne percent|how are my marks|result kaisa)\b',
        caseSensitive: false)
    .hasMatch(message);
