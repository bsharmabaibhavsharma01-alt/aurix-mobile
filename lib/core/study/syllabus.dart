import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings/settings_controller.dart';
import 'flashcards.dart' show studyClockProvider;

/// How far a chapter has got.
enum ChapterState {
  todo('Not started'),
  done('Studied'),
  revised('Revised');

  const ChapterState(this.label);
  final String label;

  ChapterState get next => ChapterState.values[(index + 1) % 3];
}

/// One chapter of a subject's syllabus.
@immutable
class Chapter {
  const Chapter({
    required this.id,
    required this.subject,
    required this.name,
    this.state = ChapterState.todo,
    this.studiedAt,
  });

  final String id;
  final String subject;
  final String name;
  final ChapterState state;

  /// When it was marked studied (for spaced revision), or null.
  final DateTime? studiedAt;

  Chapter copyWith({
    ChapterState? state,
    DateTime? studiedAt,
    bool clearStudiedAt = false,
  }) =>
      Chapter(
        id: id,
        subject: subject,
        name: name,
        state: state ?? this.state,
        studiedAt: clearStudiedAt ? null : (studiedAt ?? this.studiedAt),
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'subject': subject,
        'name': name,
        'state': state.name,
        if (studiedAt != null) 'studiedAt': studiedAt!.toIso8601String(),
      };

  static Chapter? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'];
    final subject = (j['subject'] as String? ?? '').trim();
    final name = (j['name'] as String? ?? '').trim();
    if (id is! String || subject.isEmpty || name.isEmpty) return null;
    return Chapter(
      id: id,
      subject: subject,
      name: name,
      state: ChapterState.values
              .where((s) => s.name == j['state'])
              .firstOrNull ??
          ChapterState.todo,
      studiedAt: DateTime.tryParse(j['studiedAt'] as String? ?? ''),
    );
  }
}

/// Progress of one subject: chapters studied (done or revised), revised,
/// and the total.
typedef SyllabusProgress = ({int studied, int revised, int total});

SyllabusProgress progressOf(List<Chapter> all, String subject) {
  var studied = 0, revised = 0, total = 0;
  for (final c in all) {
    if (c.subject.toLowerCase() != subject.toLowerCase()) continue;
    total++;
    if (c.state != ChapterState.todo) studied++;
    if (c.state == ChapterState.revised) revised++;
  }
  return (studied: studied, revised: revised, total: total);
}

int percentOf(SyllabusProgress p) =>
    p.total == 0 ? 0 : (p.studied * 100 / p.total).round();

/// Subjects that have chapters, in the order first added.
List<String> syllabusSubjects(List<Chapter> all) {
  final seen = <String>{};
  return [
    for (final c in all)
      if (seen.add(c.subject.toLowerCase())) c.subject,
  ];
}

/// Splits pasted text into chapter names: one per line, or separated by
/// commas or semicolons; numbering like "1." or "Ch 3 -" is dropped.
List<String> splitChapters(String text) {
  final parts = text.contains('\n') ? text.split('\n') : text.split(RegExp('[,;]'));
  final out = <String>[];
  final seen = <String>{};
  for (var p in parts) {
    p = p
        .replaceFirst(
            RegExp(r'^\s*(?:(?:ch(?:apter)?|unit)\.?\s*)?\d+\s*[.):\-–]?\s*',
                caseSensitive: false),
            '')
        .replaceFirst(RegExp(r'^\s*[-•*]\s*'), '')
        .trim();
    if (p.isEmpty) continue;
    if (p.length > 60) p = p.substring(0, 60);
    if (seen.add(p.toLowerCase())) out.add(p);
  }
  return out;
}

final syllabusProvider =
    NotifierProvider<SyllabusController, List<Chapter>>(SyllabusController.new);

/// The syllabus, kept in app storage.
class SyllabusController extends Notifier<List<Chapter>> {
  static const key = 'syllabus.v1';
  int _counter = 0;

  @override
  List<Chapter> build() {
    final raw = ref.watch(sharedPreferencesProvider).getString(key);
    if (raw == null) return const [];
    try {
      return (jsonDecode(raw) as List)
          .map(Chapter.fromJson)
          .whereType<Chapter>()
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _save() => ref.read(sharedPreferencesProvider).setString(
        key,
        jsonEncode([for (final c in state) c.toJson()]),
      );

  /// Adds chapters to [subject], skipping names already there. Returns how
  /// many were added.
  Future<int> addChapters(String subject, List<String> names,
      {ChapterState state = ChapterState.todo}) async {
    final clean = subject.trim();
    if (clean.isEmpty) return 0;
    final have = {
      for (final c in this.state)
        if (c.subject.toLowerCase() == clean.toLowerCase())
          c.name.toLowerCase(),
    };
    final now = ref.read(studyClockProvider)();
    final added = <Chapter>[];
    for (final n in names) {
      final name = n.trim();
      if (name.isEmpty || !have.add(name.toLowerCase())) continue;
      _counter++;
      added.add(Chapter(
        id: 'ch${now.microsecondsSinceEpoch}$_counter',
        subject: clean.length > 40 ? clean.substring(0, 40) : clean,
        name: name.length > 60 ? name.substring(0, 60) : name,
        state: state,
      ));
    }
    if (added.isEmpty) return 0;
    this.state = [...this.state, ...added];
    await _save();
    return added.length;
  }

  Future<void> setState(String id, ChapterState s) async {
    final now = ref.read(studyClockProvider)();
    state = [
      for (final c in state)
        if (c.id != id)
          c
        else
          switch (s) {
            ChapterState.todo => c.copyWith(state: s, clearStudiedAt: true),
            ChapterState.done => c.copyWith(state: s, studiedAt: now),
            ChapterState.revised =>
              c.copyWith(state: s, studiedAt: c.studiedAt ?? now),
          },
    ];
    await _save();
  }

  Future<void> remove(String id) async {
    state = state.where((c) => c.id != id).toList();
    await _save();
  }

  Future<void> removeSubject(String subject) async {
    state = state
        .where((c) => c.subject.toLowerCase() != subject.toLowerCase())
        .toList();
    await _save();
  }

  /// Marks the chapter named in [text] (best match) as [s]. Returns it, or
  /// null when no chapter name is in the text.
  Future<Chapter?> markByName(String text, ChapterState s) async {
    final best = findByName(text);
    if (best == null) return null;
    await setState(best.id, s);
    return best.copyWith(state: s);
  }

  /// The chapter whose name is in [text] (the longest match), or null.
  Chapter? findByName(String text) {
    final lower = text.toLowerCase();
    Chapter? best;
    for (final c in state) {
      final n = c.name.toLowerCase();
      if (n.length >= 3 && lower.contains(n)) {
        if (best == null || n.length > best.name.length) best = c;
      }
    }
    return best;
  }
}

/// "Climate ho gaya", "finished Soil chapter", "revised Minerals".
/// Returns the state the message asks for, or null.
ChapterState? chapterUpdateWanted(String message) {
  final t = message.toLowerCase();
  if (!RegExp(r'\b(chapter|ch|topic|lesson|syllabus)\b|ho gaya|ho gayi|kar liya|padh liya')
      .hasMatch(t)) {
    if (!RegExp(r'\b(finished|completed|done|revised)\b').hasMatch(t)) {
      return null;
    }
  }
  if (RegExp(r'\b(revised|revision done|revise kar liya|revise ho gaya|dohra liya)\b')
      .hasMatch(t)) {
    return ChapterState.revised;
  }
  if (RegExp(r'\b(finished|completed|done|studied|complete)\b|ho gaya|ho gayi|kar liya|padh liya|khatam')
      .hasMatch(t)) {
    return ChapterState.done;
  }
  return null;
}

/// "syllabus kitna hua", "how much syllabus is left", "geography syllabus".
bool asksSyllabus(String message) => RegExp(
        r'\bsyllabus\b.*\b(kitna|how much|left|baaki|bacha|status|progress|hua|done)\b|\b(kitna|how much)\b.*\bsyllabus\b|\bsyllabus\s*\??$',
        caseSensitive: false)
    .hasMatch(message.trim());
