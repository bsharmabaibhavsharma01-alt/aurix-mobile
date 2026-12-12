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
import '../../core/study/flashcards.dart';
import '../chat/chat_controller.dart';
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
          {'name': h.name, 'streak': goals.streak(h, DateTime.now())},
      ],
      'goals': [
        for (final g in goals.goals)
          {
            'title': g.title,
            if (g.why.isNotEmpty) 'why': g.why,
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
            if (m.note.isNotEmpty) 'note': m.note,
          },
      ],
      'chats': chats,
    };
    return const JsonEncoder.withIndent('  ').convert(data);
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
    await ref.read(auditLogProvider).clear();
  }
}
