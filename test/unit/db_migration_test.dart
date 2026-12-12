import 'dart:io';

import 'package:aurix/core/db/app_database.dart';
import 'package:aurix/core/docs/documents.dart';
import 'package:aurix/core/goals/goals.dart' as g;
import 'package:aurix/core/memory/memory.dart';
import 'package:aurix/core/money/money.dart';
import 'package:aurix/core/planner/planner.dart';
import 'package:aurix/core/planner/reminders.dart';
import 'package:aurix/core/study/flashcards.dart';
import 'package:aurix/features/chat/chat_repository.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('A version 2 database (before memory) upgrades and keeps chats',
      () async {
    final dir = await Directory.systemTemp.createTemp('aurix-db');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/aurix.db');

    // Build a database as the Day 22 app left it: no memories table.
    var db = AppDatabase(NativeDatabase(file));
    await DriftChatRepository(db)
        .createConversation('c1', 'Old chat', DateTime(2026, 12, 10));
    await db.customStatement('DROP TABLE memories');
    await db.customStatement('PRAGMA user_version = 2');
    await db.close();

    db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    final chats = await DriftChatRepository(db).watchConversations().first;
    expect(chats.single.title, 'Old chat');
    final store = DriftMemoryStore(db);
    await store.put(
      MemoryItem(id: 'm1', text: 'Likes tea', createdAt: DateTime(2026, 12)),
    );
    expect((await store.all()).single.text, 'Likes tea');
    await store.remove('m1');
    expect(await store.all(), isEmpty);
  });

  test('A version 3 database (before the planner) gets the planner table',
      () async {
    final dir = await Directory.systemTemp.createTemp('aurix-db');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/aurix.db');
    var db = AppDatabase(NativeDatabase(file));
    await DriftMemoryStore(db).put(
      MemoryItem(id: 'm1', text: 'Likes tea', createdAt: DateTime(2026, 12)),
    );
    await db.customStatement('DROP TABLE planner_items');
    await db.customStatement('PRAGMA user_version = 3');
    await db.close();

    db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    expect((await DriftMemoryStore(db).all()).single.text, 'Likes tea');
    final store = DriftPlannerStore(db);
    final item = PlanItem(
      id: 'p1',
      title: 'Call Ma',
      createdAt: DateTime(2026, 12, 11),
      kind: PlanKind.reminder,
      due: DateTime(2026, 12, 11, 17),
      hasTime: true,
      repeat: RepeatRule.daily,
      important: true,
      notifyId: 42,
    );
    await store.put(item);
    final back = (await store.all()).single;
    expect(back.title, 'Call Ma');
    expect(back.kind, PlanKind.reminder);
    expect(back.repeat, RepeatRule.daily);
    expect(back.important, isTrue);
    expect(back.notifyId, 42);
    await store.put(back.copyWith(done: true, doneAt: DateTime(2026, 12, 11)));
    expect((await store.all()).single.done, isTrue);
    await store.remove('p1');
    expect(await store.all(), isEmpty);
  });

  test(
      'A version 4 database gets flashcards; deleting a deck deletes its cards',
      () async {
    final dir = await Directory.systemTemp.createTemp('aurix-db');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/aurix.db');
    var db = AppDatabase(NativeDatabase(file));
    await db.customStatement('DROP TABLE study_cards');
    await db.customStatement('DROP TABLE study_decks');
    await db.customStatement('PRAGMA user_version = 4');
    await db.close();

    db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    final store = DriftFlashcardStore(db);
    final t = DateTime(2026, 12, 11);
    await store.putDeck(Deck(id: 'd1', name: 'Physics', createdAt: t));
    await store.putCard(
      Flashcard(
        id: 'c1',
        deckId: 'd1',
        front: 'Unit of force',
        back: 'Newton',
        due: t,
        createdAt: t,
      ),
    );
    final card = (await store.cards()).single;
    await store.putCard(card.copyWith(box: 3));
    expect((await store.cards()).single.box, 3);
    expect((await store.decks()).single.name, 'Physics');
    await store.removeDeck('d1');
    expect(await store.decks(), isEmpty);
    expect(await store.cards(), isEmpty);
    await store.putDeck(Deck(id: 'd2', name: 'X', createdAt: t));
    await store.putCard(Flashcard(
        id: 'c2', deckId: 'd2', front: 'a', back: 'b', due: t, createdAt: t));
    await store.removeCard('c2');
    expect(await store.cards(), isEmpty);
  });

  test('A version 5 database gets the documents table', () async {
    final dir = await Directory.systemTemp.createTemp('aurix-db');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/aurix.db');
    var db = AppDatabase(NativeDatabase(file));
    await db.customStatement('DROP TABLE documents');
    await db.customStatement('PRAGMA user_version = 5');
    await db.close();

    db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    final store = DriftDocStore(db);
    final doc = DocItem(
      id: 'x',
      name: 'Notes.pdf',
      kind: 'pdf',
      text: 'Hello',
      pages: 2,
      addedAt: DateTime(2026, 12, 11),
    );
    await store.put(doc);
    final back = (await store.all()).single;
    expect(back.pages, 2);
    expect(back.text, 'Hello');
    await store.put(back.renamed('My notes'));
    expect((await store.all()).single.name, 'My notes');
    await store.remove('x');
    expect(await store.all(), isEmpty);
  });

  test('A version 6 database gets habits and goals, and keeps files',
      () async {
    final dir = await Directory.systemTemp.createTemp('aurix-db');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/aurix.db');
    var db = AppDatabase(NativeDatabase(file));
    await DriftDocStore(db).put(DocItem(
      id: 'd',
      name: 'Old.pdf',
      kind: 'pdf',
      text: 'kept',
      pages: 1,
      addedAt: DateTime(2026, 12, 1),
    ));
    await db.customStatement('DROP TABLE habits');
    await db.customStatement('DROP TABLE habit_checks');
    await db.customStatement('DROP TABLE goals');
    await db.customStatement('PRAGMA user_version = 6');
    await db.close();

    db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    expect((await DriftDocStore(db).all()).single.text, 'kept');
    final store = g.DriftGoalStore(db);
    final t = DateTime(2026, 12, 11);
    await store.putHabit(g.Habit(
      id: 'h',
      name: 'Read',
      createdAt: t,
      days: g.weekdaysOnly,
      remindAt: 7 * 60,
      notifyId: 42,
    ));
    await store.setCheck('h', '2026-12-11', true);
    await store.putGoal(g.Goal(id: 'g', title: 'Score 95%', createdAt: t,
        progress: 40));
    var all = await store.load();
    expect(all.habits.single.remindAt, 7 * 60);
    expect(all.habits.single.days, g.weekdaysOnly);
    expect(all.checks['h'], {'2026-12-11'});
    expect(all.goals.single.progress, 40);

    await store.setCheck('h', '2026-12-11', false);
    await store.removeGoal('g');
    await store.removeHabit('h');
    all = await store.load();
    expect(all.habits, isEmpty);
    expect(all.goals, isEmpty);
    expect(all.checks['h'] ?? const <String>{}, isEmpty);
  });

  test('A version 7 database gets the money table', () async {
    final dir = await Directory.systemTemp.createTemp('aurix-db');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/aurix.db');
    var db = AppDatabase(NativeDatabase(file));
    await db.customStatement('DROP TABLE money_entries');
    await db.customStatement('PRAGMA user_version = 7');
    await db.close();

    db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    final store = DriftMoneyStore(db);
    await store.put(MoneyItem(
      id: 'm',
      paise: 12050,
      category: MoneyCategory.food,
      note: 'Lunch',
      at: DateTime(2026, 12, 12),
    ));
    final back = (await store.all()).single;
    expect(back.paise, 12050);
    expect(back.category, MoneyCategory.food);
    expect(back.earned, isFalse);
    await store.remove('m');
    expect(await store.all(), isEmpty);
  });
}
