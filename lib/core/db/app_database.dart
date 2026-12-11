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
@TableIndex(name: 'messages_by_conversation', columns: {#conversationId, #createdAt})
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

@DriftDatabase(tables: [Conversations, Messages])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}
