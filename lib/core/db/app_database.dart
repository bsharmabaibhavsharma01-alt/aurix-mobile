import 'package:drift/drift.dart';

part 'app_database.g.dart';

/// One conversation in the chat history.
class Conversations extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  BoolColumn get pinned => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// One chat bubble.
@TableIndex(
    name: 'messages_by_conversation', columns: {#conversationId, #createdAt})
class Messages extends Table {
  TextColumn get id => text()();
  TextColumn get conversationId =>
      text().references(Conversations, #id, onDelete: KeyAction.cascade)();

  /// "user" or "aurix".
  TextColumn get author => text()();
  TextColumn get body => text()();
  DateTimeColumn get createdAt => dateTime()();

  /// "done", "stopped" or "failed" (answers being written are not saved).
  TextColumn get state => text()();
  TextColumn get engine => text().nullable()();
  TextColumn get error => text().nullable()();
  TextColumn get errorKind => text().nullable()();
  TextColumn get notice => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Safety audit log: every action AURIX checked, and what was decided.
class AuditEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get at => dateTime()();

  /// ActionKind name, or a system event such as "emergencyStop".
  TextColumn get action => text()();

  /// "safe", "askFirst" or "blocked".
  TextColumn get level => text()();

  /// "allowed", "approved", "declined" or "blocked".
  TextColumn get decision => text()();
  TextColumn get detail => text().withDefault(const Constant(''))();
}

/// Facts the user asked AURIX to remember (Days 41–60).
class Memories extends Table {
  TextColumn get id => text()();
  TextColumn get content => text()();
  DateTimeColumn get createdAt => dateTime()();

  /// "you" (typed or said by the user) or "suggested" (AURIX noticed it
  /// and the user approved).
  TextColumn get source => text().withDefault(const Constant('you'))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DriftDatabase(tables: [Conversations, Messages, AuditEntries, Memories])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (m, from, to) async {
          if (from < 2) await m.createTable(auditEntries);
          if (from < 3) await m.createTable(memories);
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}
