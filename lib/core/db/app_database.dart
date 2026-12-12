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

/// Planner items: tasks, reminders and alarms (Month 3).
class PlannerItems extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get notes => text().withDefault(const Constant(''))();

  /// "task", "reminder" or "alarm".
  TextColumn get kind => text().withDefault(const Constant('task'))();

  /// Day (and time, when [hasTime]) it is due or rings.
  DateTimeColumn get due => dateTime().nullable()();
  BoolColumn get hasTime => boolean().withDefault(const Constant(false))();

  /// "none", "daily", "weekdays" or "weekly".
  TextColumn get repeat => text().withDefault(const Constant('none'))();

  /// 0 normal, 1 important.
  IntColumn get priority => integer().withDefault(const Constant(0))();
  BoolColumn get done => boolean().withDefault(const Constant(false))();
  DateTimeColumn get doneAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  /// Id of the phone notification, so it can be cancelled.
  IntColumn get notifyId => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Flashcard decks (Days 81–90).
class StudyDecks extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Flashcards, reviewed with a simple Leitner schedule.
class StudyCards extends Table {
  TextColumn get id => text()();
  TextColumn get deckId =>
      text().references(StudyDecks, #id, onDelete: KeyAction.cascade)();
  TextColumn get front => text()();
  TextColumn get back => text()();

  /// Leitner box, 1 (new or forgotten) to 5 (well known).
  IntColumn get box => integer().withDefault(const Constant(1))();

  /// When the card is next due for review.
  DateTimeColumn get due => dateTime()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Files the user added: their text, for questions and summaries
/// (Days 91–100). The original file is not copied.
class Documents extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();

  /// "pdf", "docx", "txt", "md", "csv"…
  TextColumn get kind => text()();
  TextColumn get content => text()();
  IntColumn get pages => integer().withDefault(const Constant(0))();
  DateTimeColumn get addedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Habits to do on some weekdays (Month 6).
class Habits extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();

  /// Weekdays as bits: Monday = 1, Tuesday = 2, … Sunday = 64.
  IntColumn get days => integer().withDefault(const Constant(127))();

  /// Reminder time as minutes after midnight, or null for none.
  IntColumn get remindAt => integer().nullable()();
  IntColumn get notifyId => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// One tick of a habit on one day ("2026-12-11").
class HabitChecks extends Table {
  TextColumn get habitId =>
      text().references(Habits, #id, onDelete: KeyAction.cascade)();
  TextColumn get day => text()();

  @override
  Set<Column<Object>> get primaryKey => {habitId, day};
}

/// Bigger goals with a target date and progress.
class Goals extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get why => text().withDefault(const Constant(''))();
  DateTimeColumn get target => dateTime().nullable()();
  IntColumn get progress => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Money spent or earned (V2). Amounts are kept in paise.
class MoneyEntries extends Table {
  TextColumn get id => text()();
  IntColumn get paise => integer()();

  /// True for money coming in; false for spending.
  BoolColumn get earned => boolean().withDefault(const Constant(false))();
  TextColumn get category => text()();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get at => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DriftDatabase(
  tables: [
    Conversations,
    Messages,
    AuditEntries,
    Memories,
    PlannerItems,
    StudyDecks,
    StudyCards,
    Documents,
    Habits,
    HabitChecks,
    Goals,
    MoneyEntries,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 8;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (m, from, to) async {
          if (from < 2) await m.createTable(auditEntries);
          if (from < 3) await m.createTable(memories);
          if (from < 4) await m.createTable(plannerItems);
          if (from < 5) {
            await m.createTable(studyDecks);
            await m.createTable(studyCards);
          }
          if (from < 6) await m.createTable(documents);
          if (from < 7) {
            await m.createTable(habits);
            await m.createTable(habitChecks);
            await m.createTable(goals);
          }
          if (from < 8) await m.createTable(moneyEntries);
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}
