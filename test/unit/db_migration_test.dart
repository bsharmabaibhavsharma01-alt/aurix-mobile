import 'dart:io';

import 'package:aurix/core/db/app_database.dart';
import 'package:aurix/core/memory/memory.dart';
import 'package:aurix/core/planner/planner.dart';
import 'package:aurix/core/planner/reminders.dart';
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
}
