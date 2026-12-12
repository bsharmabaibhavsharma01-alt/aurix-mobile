import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/build_info.dart';
import '../../core/docs/documents.dart';
import '../../core/goals/goals.dart';
import '../../core/memory/memory.dart';
import '../../core/money/money.dart';
import '../../core/planner/planner.dart';
import '../../core/safety/safety.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/study/exams.dart';
import '../../core/study/flashcards.dart';
import '../../core/study/marks.dart';
import '../../core/study/syllabus.dart';
import '../../core/study/timetable.dart';
import '../../core/planner/reminders.dart';
import '../chat/chat_controller.dart';
import '../chat/chat_message.dart';
import '../chat/chat_repository.dart';

/// Everything AURIX keeps about you, in one place: count it, copy it out,
/// or wipe it.
final myDataProvider = Provider<MyData>(MyData.new);

class MyDataCounts {
  const MyDataCounts({
    required this.chats,
    required this.memories,
    required this.plans,
    required this.cards,
    required this.files,
    required this.habitsAndGoals,
    this.money = 0,
  });

  final int money;

  final int chats;
  final int memories;
  final int plans;
  final int cards;
  final int files;
  final int habitsAndGoals;

  int get total =>
      chats + memories + plans + cards + files + habitsAndGoals + money;
}

/// What a backup copy holds.
class RestorePreview {
  const RestorePreview({
    required this.memories,
    required this.plans,
    required this.decks,
    required this.habits,
    required this.goals,
    required this.money,
    this.exams = 0,
    this.classes = 0,
    required this.chats,
  });

  final int memories;
  final int plans;
  final int decks;
  final int habits;
  final int goals;
  final int money;
  final int exams;
  final int classes;
  final int chats;

  String get summary => '$memories memories, $plans open tasks and '
      'reminders, $decks study decks, $habits habits, $goals goals, '
      '$money money entries, $exams exams, $classes classes and '
      '$chats chats';
}

class MyData {
  MyData(this.ref);

  final Ref ref;

  Future<void> _ready() async {
    await Future.wait([
      ref.read(memoriesProvider.notifier).ready(),
      ref.read(plannerProvider.notifier).ready(),
      ref.read(flashcardsProvider.notifier).ready(),
      ref.read(documentsProvider.notifier).ready(),
      ref.read(goalsProvider.notifier).ready(),
      ref.read(moneyProvider.notifier).ready(),
    ]);
  }

  Future<MyDataCounts> counts() async {
    await _ready();
    final chats = await ref.read(chatRepositoryProvider).search('');
    final goals = ref.read(goalsProvider);
    return MyDataCounts(
      chats: chats.length,
      memories: ref.read(memoriesProvider).length,
      plans: ref.read(plannerProvider).length,
      cards: ref.read(flashcardsProvider).cards.length,
      files: ref.read(documentsProvider).length,
      habitsAndGoals: goals.habits.length + goals.goals.length,
      money: ref.read(moneyProvider).length,
    );
  }

  /// A readable JSON copy. File contents are left out (they can be huge);
  /// their names are listed. AI keys are never included.
  Future<String> export() async {
    await _ready();
    final repo = ref.read(chatRepositoryProvider);
    final chats = <Map<String, Object?>>[];
    for (final c in await repo.search('')) {
      final messages = await repo.messages(c.id);
      chats.add({
        'title': c.title,
        'updated': c.updatedAt.toIso8601String(),
        'messages': [
          for (final m in messages)
            {
              'from': m.author.name,
              'at': m.createdAt.toIso8601String(),
              'text': m.text,
            },
        ],
      });
    }
    final study = ref.read(flashcardsProvider);
    final goals = ref.read(goalsProvider);
    final settings = ref.read(settingsProvider);
    final data = <String, Object?>{
      'app': 'AURIX',
      'version': BuildInfo.version,
      'exported': DateTime.now().toIso8601String(),
      'profile': {'name': settings.name, 'language': settings.language.code},
      'memories': [
        for (final m in ref.read(memoriesProvider))
          {'text': m.text, 'saved': m.createdAt.toIso8601String()},
      ],
      'planner': [
        for (final p in ref.read(plannerProvider))
          {
            'title': p.title,
            'kind': p.kind.name,
            if (p.notes.isNotEmpty) 'notes': p.notes,
            if (p.due != null) 'due': p.due!.toIso8601String(),
            'hasTime': p.hasTime,
            'repeat': p.repeat.name,
            'important': p.important,
            'done': p.done,
          },
      ],
      'study': [
        for (final d in study.decks)
          {
            'deck': d.name,
            'cards': [
              for (final c in study.cards.where((c) => c.deckId == d.id))
                {'front': c.front, 'back': c.back},
            ],
          },
      ],
      'files': [
        for (final f in ref.read(documentsProvider))
          {'name': f.name, 'type': f.kind, 'pages': f.pages},
      ],
      'habits': [
        for (final h in goals.habits)
          {
            'name': h.name,
            'days': h.days,
            if (h.remindAt != null) 'remindAt': h.remindAt,
            'streak': goals.streak(h, DateTime.now()),
          },
      ],
      'goals': [
        for (final g in goals.goals)
          {
            'title': g.title,
            if (g.why.isNotEmpty) 'why': g.why,
            if (g.target != null) 'target': g.target!.toIso8601String(),
            'progress': g.progress,
          },
      ],
      'money': [
        for (final m in ref.read(moneyProvider))
          {
            'at': m.at.toIso8601String(),
            'rupees': m.rupees,
            'type': m.earned ? 'earned' : 'spent',
            'category': m.category.label,
            'categoryId': m.category.name,
            if (m.note.isNotEmpty) 'note': m.note,
          },
      ],
      'exams': [
        for (final e in ref.read(examsProvider))
          {'subject': e.subject, 'date': e.day.toIso8601String()},
      ],
      'timetable': [
        for (final c in ref.read(timetableProvider))
          {
            'day': weekdayLong[c.weekday - 1],
            'weekday': c.weekday,
            'start': clockText(c.start),
            'startMinutes': c.start,
            'endMinutes': c.end,
            'subject': c.subject,
          },
      ],
      'marks': [
        for (final m in ref.read(marksProvider))
          {
            'subject': m.subject,
            'got': m.got,
            'outOf': m.outOf,
            'date': m.date.toIso8601String(),
            if (m.name.isNotEmpty) 'name': m.name,
          },
      ],
      'syllabus': [
        for (final c in ref.read(syllabusProvider))
          {'subject': c.subject, 'chapter': c.name, 'state': c.state.name},
      ],
      'chats': chats,
    };
    return const JsonEncoder.withIndent('  ').convert(data);
  }

  /// What a backup file holds, before restoring it. Throws
  /// [FormatException] when it is not an AURIX copy.
  static RestorePreview preview(String json) {
    final data = jsonDecode(json);
    if (data is! Map || data['app'] != 'AURIX') {
      throw const FormatException('This is not an AURIX data copy.');
    }
    int count(String key) => (data[key] is List) ? (data[key] as List).length : 0;
    return RestorePreview(
      memories: count('memories'),
      plans: (data['planner'] as List? ?? const [])
          .where((p) => p is Map && p['done'] != true)
          .length,
      decks: count('study'),
      habits: count('habits'),
      goals: count('goals'),
      money: count('money'),
      exams: count('exams'),
      classes: count('timetable'),
      chats: count('chats'),
    );
  }

  /// Adds what a backup file holds to what is already here, skipping
  /// anything that is already saved. Files and AI keys are not in a copy.
  Future<int> restore(String json) async {
    preview(json); // checks it is an AURIX copy
    final data = jsonDecode(json) as Map;
    await _ready();
    var added = 0;
    List<Map> list(String key) =>
        [for (final x in (data[key] as List? ?? const [])) if (x is Map) x];
    DateTime? date(Object? v) => v is String ? DateTime.tryParse(v) : null;

    final memories = ref.read(memoriesProvider.notifier);
    for (final m in list('memories')) {
      final text = m['text'];
      if (text is String && await memories.add(text) != null) added++;
    }

    final planner = ref.read(plannerProvider.notifier);
    final havePlans = {
      for (final p in ref.read(plannerProvider)) '${p.title}|${p.due}',
    };
    for (final p in list('planner')) {
      final title = p['title'];
      if (title is! String || title.trim().isEmpty || p['done'] == true) {
        continue;
      }
      final due = date(p['due']);
      if (!havePlans.add('$title|$due')) continue;
      await planner.add(planner.draft(
        title,
        kind: PlanKind.values.firstWhere((k) => k.name == p['kind'],
            orElse: () => PlanKind.task),
        due: due,
        hasTime: p['hasTime'] == true && due != null,
        repeat: RepeatRule.fromName(p['repeat'] as String?),
        notes: p['notes'] as String? ?? '',
        important: p['important'] == true,
      ));
      added++;
    }

    final study = ref.read(flashcardsProvider.notifier);
    for (final d in list('study')) {
      final name = d['deck'];
      if (name is! String || name.trim().isEmpty) continue;
      final existing = ref
          .read(flashcardsProvider)
          .decks
          .where((x) => x.name.toLowerCase() == name.toLowerCase())
          .firstOrNull;
      final deck = existing ?? await study.addDeck(name);
      if (existing == null) added++;
      final have = {
        for (final c in ref.read(flashcardsProvider).inDeck(deck.id))
          '${c.front}|${c.back}',
      };
      final pairs = <(String, String)>[
        for (final c in (d['cards'] as List? ?? const []))
          if (c is Map &&
              c['front'] is String &&
              c['back'] is String &&
              !have.contains('${c['front']}|${c['back']}'))
            (c['front'] as String, c['back'] as String),
      ];
      if (pairs.isNotEmpty) added += await study.addCards(deck.id, pairs);
    }

    final goals = ref.read(goalsProvider.notifier);
    final g = ref.read(goalsProvider);
    final habitNames = {for (final h in g.habits) h.name.toLowerCase()};
    for (final h in list('habits')) {
      final name = h['name'];
      if (name is! String || !habitNames.add(name.toLowerCase())) continue;
      await goals.addHabit(
        name,
        days: h['days'] is int ? h['days'] as int : everyDay,
        remindAt: h['remindAt'] is int ? h['remindAt'] as int : null,
      );
      added++;
    }
    final goalTitles = {for (final x in g.goals) x.title.toLowerCase()};
    for (final x in list('goals')) {
      final title = x['title'];
      if (title is! String || !goalTitles.add(title.toLowerCase())) continue;
      final goal = await goals.addGoal(title,
          why: x['why'] as String? ?? '', target: date(x['target']));
      final progress = x['progress'];
      if (progress is int && progress > 0) {
        await goals.updateGoal(goal.copyWith(progress: progress.clamp(0, 100)));
      }
      added++;
    }

    final money = ref.read(moneyProvider.notifier);
    final haveMoney = {
      for (final m in ref.read(moneyProvider)) '${m.at}|${m.paise}|${m.note}',
    };
    for (final m in list('money')) {
      final at = date(m['at']);
      final r = m['rupees'];
      if (at == null || r is! num || r <= 0) continue;
      final paise = (r * 100).round();
      final note = m['note'] as String? ?? '';
      if (!haveMoney.add('$at|$paise|$note')) continue;
      await money.add(
        paise,
        earned: m['type'] == 'earned',
        note: note,
        category: MoneyCategory.fromName(m['categoryId'] as String?),
        at: at,
      );
      added++;
    }

    final exams = ref.read(examsProvider.notifier);
    final haveExams = {
      for (final e in ref.read(examsProvider)) '${e.subject}|${e.day}',
    };
    for (final e in list('exams')) {
      final subject = e['subject'];
      final day = date(e['date']);
      if (subject is! String || subject.trim().isEmpty || day == null) continue;
      final d = DateTime(day.year, day.month, day.day);
      if (!haveExams.add('${subject.trim()}|$d')) continue;
      await exams.add(subject, d);
      added++;
    }

    final table = ref.read(timetableProvider.notifier);
    final haveClasses = {
      for (final c in ref.read(timetableProvider))
        '${c.weekday}|${c.start}|${c.end}|${c.subject}',
    };
    for (final c in list('timetable')) {
      final w = c['weekday'], s = c['startMinutes'], e = c['endMinutes'];
      final subject = c['subject'];
      if (w is! int || s is! int || e is! int || subject is! String) continue;
      if (!haveClasses.add('$w|$s|$e|${subject.trim()}')) continue;
      if (await table.add(subject, w, s, e) != null) added++;
    }

    final marks = ref.read(marksProvider.notifier);
    final haveMarks = {
      for (final m in ref.read(marksProvider))
        '${m.subject}|${m.got}|${m.outOf}|${m.date}',
    };
    for (final m in list('marks')) {
      final subject = m['subject'], got = m['got'], out = m['outOf'];
      final at = date(m['date']);
      if (subject is! String || got is! num || out is! num || at == null) {
        continue;
      }
      if (!haveMarks.add('$subject|${got.toDouble()}|${out.toDouble()}|$at')) {
        continue;
      }
      if (await marks.add(subject, got.toDouble(), out.toDouble(),
              date: at, name: m['name'] as String? ?? '') !=
          null) {
        added++;
      }
    }

    final syllabus = ref.read(syllabusProvider.notifier);
    for (final c in list('syllabus')) {
      final subject = c['subject'], name = c['chapter'];
      if (subject is! String || name is! String) continue;
      final st = ChapterState.values
              .where((s) => s.name == c['state'])
              .firstOrNull ??
          ChapterState.todo;
      added += await syllabus.addChapters(subject, [name], state: st);
    }

    final repo = ref.read(chatRepositoryProvider);
    final haveChats = {
      for (final c in await repo.search('')) c.title,
    };
    var n = 0;
    for (final c in list('chats')) {
      final title = c['title'];
      final at = date(c['updated']);
      if (title is! String || at == null || !haveChats.add(title)) continue;
      n++;
      final id = 'c-restored-${at.microsecondsSinceEpoch}-$n';
      await repo.createConversation(id, title, at);
      var k = 0;
      for (final m in (c['messages'] as List? ?? const [])) {
        if (m is! Map || m['text'] is! String) continue;
        k++;
        await repo.saveMessage(
          id,
          ChatMessage(
            id: '$id-$k',
            author: m['from'] == 'user' ? ChatAuthor.user : ChatAuthor.aurix,
            text: m['text'] as String,
            createdAt: date(m['at']) ?? at,
          ),
        );
      }
      added++;
    }
    return added;
  }

  /// Deletes chats, memories, plans (and their reminders), study cards,
  /// files, habits and goals, and the action history. AI keys and the
  /// app's settings stay.
  Future<void> wipe() async {
    await _ready();
    await ref.read(chatRepositoryProvider).deleteAll();
    ref.read(chatProvider.notifier).forget(null);
    await ref.read(memoriesProvider.notifier).clear();
    final planner = ref.read(plannerProvider.notifier);
    for (final p in [...ref.read(plannerProvider)]) {
      await planner.remove(p.id);
    }
    final study = ref.read(flashcardsProvider.notifier);
    for (final d in [...ref.read(flashcardsProvider).decks]) {
      await study.removeDeck(d.id);
    }
    final docs = ref.read(documentsProvider.notifier);
    for (final d in [...ref.read(documentsProvider)]) {
      await docs.remove(d.id);
    }
    final goals = ref.read(goalsProvider.notifier);
    final g = ref.read(goalsProvider);
    for (final h in [...g.habits]) {
      await goals.removeHabit(h.id);
    }
    for (final x in [...g.goals]) {
      await goals.removeGoal(x.id);
    }
    final money = ref.read(moneyProvider.notifier);
    for (final m in [...ref.read(moneyProvider)]) {
      await money.remove(m.id);
    }
    final exams = ref.read(examsProvider.notifier);
    for (final e in [...ref.read(examsProvider)]) {
      await exams.remove(e.id);
    }
    final table = ref.read(timetableProvider.notifier);
    for (final c in [...ref.read(timetableProvider)]) {
      await table.remove(c.id);
    }
    final marks = ref.read(marksProvider.notifier);
    for (final m in [...ref.read(marksProvider)]) {
      await marks.remove(m.id);
    }
    final syllabus = ref.read(syllabusProvider.notifier);
    for (final s in syllabusSubjects(ref.read(syllabusProvider))) {
      await syllabus.removeSubject(s);
    }
    await ref.read(auditLogProvider).clear();
  }
}
