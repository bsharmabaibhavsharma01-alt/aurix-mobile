import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/chat/chat_repository.dart';
import '../db/app_database.dart';
import '../safety/safety.dart';
import 'reminders.dart';

/// What a planner item is.
enum PlanKind {
  task('Task'),
  reminder('Reminder'),
  alarm('Alarm');

  const PlanKind(this.label);
  final String label;

  static PlanKind fromName(String? name) =>
      PlanKind.values.firstWhere((k) => k.name == name, orElse: () => task);
}

/// One task, reminder or alarm.
@immutable
class PlanItem {
  const PlanItem({
    required this.id,
    required this.title,
    required this.createdAt,
    this.notes = '',
    this.kind = PlanKind.task,
    this.due,
    this.hasTime = false,
    this.repeat = RepeatRule.none,
    this.important = false,
    this.done = false,
    this.doneAt,
    this.notifyId = 0,
  });

  final String id;
  final String title;
  final String notes;
  final PlanKind kind;

  /// Day it is due; the time counts only when [hasTime].
  final DateTime? due;
  final bool hasTime;
  final RepeatRule repeat;
  final bool important;
  final bool done;
  final DateTime? doneAt;
  final DateTime createdAt;
  final int notifyId;

  /// Rings on the phone (a reminder or alarm with a time, or a timed task).
  bool get rings => due != null && hasTime;

  PlanItem copyWith({
    String? title,
    String? notes,
    PlanKind? kind,
    DateTime? due,
    bool clearDue = false,
    bool? hasTime,
    RepeatRule? repeat,
    bool? important,
    bool? done,
    DateTime? doneAt,
    bool clearDoneAt = false,
    int? notifyId,
  }) =>
      PlanItem(
        id: id,
        title: title ?? this.title,
        notes: notes ?? this.notes,
        kind: kind ?? this.kind,
        due: clearDue ? null : (due ?? this.due),
        hasTime: clearDue ? false : (hasTime ?? this.hasTime),
        repeat: repeat ?? this.repeat,
        important: important ?? this.important,
        done: done ?? this.done,
        doneAt: clearDoneAt ? null : (doneAt ?? this.doneAt),
        createdAt: createdAt,
        notifyId: notifyId ?? this.notifyId,
      );
}

/// Saves planner items. Drift (encrypted database) on phones; in memory in
/// tests.
abstract interface class PlannerStore {
  Future<List<PlanItem>> all();
  Future<void> put(PlanItem item);
  Future<void> remove(String id);
}

class DriftPlannerStore implements PlannerStore {
  DriftPlannerStore(this.db);

  final AppDatabase db;

  @override
  Future<List<PlanItem>> all() async {
    final rows = await db.select(db.plannerItems).get();
    return [
      for (final r in rows)
        PlanItem(
          id: r.id,
          title: r.title,
          notes: r.notes,
          kind: PlanKind.fromName(r.kind),
          due: r.due,
          hasTime: r.hasTime,
          repeat: RepeatRule.fromName(r.repeat),
          important: r.priority > 0,
          done: r.done,
          doneAt: r.doneAt,
          createdAt: r.createdAt,
          notifyId: r.notifyId,
        ),
    ];
  }

  @override
  Future<void> put(PlanItem i) =>
      db.into(db.plannerItems).insertOnConflictUpdate(
            PlannerItemsCompanion.insert(
              id: i.id,
              title: i.title,
              notes: Value(i.notes),
              kind: Value(i.kind.name),
              due: Value(i.due),
              hasTime: Value(i.hasTime),
              repeat: Value(i.repeat.name),
              priority: Value(i.important ? 1 : 0),
              done: Value(i.done),
              doneAt: Value(i.doneAt),
              createdAt: i.createdAt,
              notifyId: Value(i.notifyId),
            ),
          );

  @override
  Future<void> remove(String id) =>
      (db.delete(db.plannerItems)..where((p) => p.id.equals(id))).go();
}

class InMemoryPlannerStore implements PlannerStore {
  InMemoryPlannerStore([List<PlanItem> items = const []]) : items = [...items];

  final List<PlanItem> items;

  @override
  Future<List<PlanItem>> all() async => [...items];

  @override
  Future<void> put(PlanItem item) async {
    items.removeWhere((i) => i.id == item.id);
    items.add(item);
  }

  @override
  Future<void> remove(String id) async => items.removeWhere((i) => i.id == id);
}

final plannerStoreProvider = Provider<PlannerStore>(
  (ref) => DriftPlannerStore(ref.watch(appDatabaseProvider)),
);

final plannerClockProvider =
    Provider<DateTime Function()>((ref) => DateTime.now);

/// Result of adding or changing an item.
enum RingResult {
  /// Nothing to ring (no time set, or done).
  none,

  /// The phone will ring at the time.
  scheduled,

  /// The time has already passed.
  past,

  /// Notifications are not allowed, or the phone refused.
  notAllowed,

  /// Blocked by the safety rules.
  blocked,
}

final plannerProvider =
    NotifierProvider<PlannerController, List<PlanItem>>(PlannerController.new);

class PlannerController extends Notifier<List<PlanItem>> {
  int _counter = 0;
  Future<void>? _loading;
  bool _asked = false;

  PlannerStore get _store => ref.read(plannerStoreProvider);
  ReminderScheduler get _rings => ref.read(reminderSchedulerProvider);
  DateTime _now() => ref.read(plannerClockProvider)();

  @override
  List<PlanItem> build() {
    _loading = _load();
    final sub = ref.read(reminderSchedulerProvider).taps.listen(handleTap);
    ref.onDispose(sub.cancel);
    return const [];
  }

  /// A tap on a reminder's Done or Snooze button.
  Future<void> handleTap(ReminderTap tap) async {
    await ready();
    final item = state.where((i) => i.id == tap.itemId).firstOrNull;
    if (item == null) return;
    switch (tap.action) {
      case 'done':
        if (!item.done) await toggleDone(item.id);
      case 'snooze':
        final at = _now().add(const Duration(minutes: 10));
        if (item.repeat == RepeatRule.none) {
          await update(item.copyWith(due: at, hasTime: true));
        } else {
          // A repeating reminder keeps its time; one extra ring in 10 min.
          await _rings.schedule(
            id: (item.notifyId + 7) & 0x7fffffff,
            title: item.title,
            body: 'Snoozed reminder',
            at: at,
            alarm: item.kind == PlanKind.alarm,
            payload: item.id,
          );
        }
    }
  }

  Future<void> _load() async {
    try {
      final items = await ref.read(plannerStoreProvider).all();
      if (ref.mounted) state = sortPlan(items);
    } catch (_) {
      // A closed database leaves the planner empty.
    }
  }

  Future<void> ready() => _loading ?? Future<void>.value();

  /// Creates a new item (not yet saved).
  PlanItem draft(
    String title, {
    PlanKind kind = PlanKind.task,
    DateTime? due,
    bool hasTime = false,
    RepeatRule repeat = RepeatRule.none,
    String notes = '',
    bool important = false,
  }) {
    _counter++;
    final now = _now();
    return PlanItem(
      id: 'p-${now.microsecondsSinceEpoch}-$_counter',
      title: title.trim(),
      notes: notes.trim(),
      kind: kind,
      due: due,
      hasTime: hasTime,
      repeat: repeat,
      important: important,
      createdAt: now,
      notifyId: (now.millisecondsSinceEpoch ~/ 1000 * 100 + _counter % 100) &
          0x7fffffff,
    );
  }

  Future<RingResult> add(PlanItem item) async {
    await ready();
    state = sortPlan([...state, item]);
    await _store.put(item);
    return _ring(item);
  }

  Future<RingResult> update(PlanItem item) async {
    await ready();
    final old = state.where((i) => i.id == item.id).firstOrNull;
    state = sortPlan([for (final i in state) i.id == item.id ? item : i]);
    await _store.put(item);
    if (old != null && old.rings) await _rings.cancel(old.notifyId);
    return _ring(item);
  }

  Future<void> toggleDone(String id) async {
    await ready();
    final item = state.where((i) => i.id == id).firstOrNull;
    if (item == null) return;
    final done = !item.done;
    await update(
      item.copyWith(
        done: done,
        doneAt: done ? _now() : null,
        clearDoneAt: !done,
      ),
    );
  }

  Future<void> remove(String id) async {
    await ready();
    final item = state.where((i) => i.id == id).firstOrNull;
    state = state.where((i) => i.id != id).toList();
    await _store.remove(id);
    if (item != null && item.rings) await _rings.cancel(item.notifyId);
  }

  /// Removes finished items.
  Future<int> clearDone() async {
    await ready();
    final done = state.where((i) => i.done).toList();
    for (final i in done) {
      await remove(i.id);
    }
    return done.length;
  }

  Future<RingResult> _ring(PlanItem item) async {
    if (!item.rings || item.done) return RingResult.none;
    final due = item.due!;
    if (item.repeat == RepeatRule.none && !due.isAfter(_now())) {
      return RingResult.past;
    }
    final kind = item.kind == PlanKind.alarm
        ? ActionKind.setAlarm
        : ActionKind.createReminder;
    final decision = await ref
        .read(safetyProvider.notifier)
        .check(kind, detail: item.title, ask: (_, __) async => true);
    if (!passed(decision)) return RingResult.blocked;
    if (!_asked) {
      _asked = true;
      final allowed = await _rings.requestPermission();
      if (!allowed) return RingResult.notAllowed;
    }
    final ok = await _rings.schedule(
      id: item.notifyId,
      title: item.kind == PlanKind.alarm ? '⏰ ${item.title}' : item.title,
      body: item.notes.isNotEmpty
          ? item.notes
          : (item.kind == PlanKind.alarm ? 'AURIX alarm' : 'AURIX reminder'),
      at: due,
      alarm: item.kind == PlanKind.alarm,
      repeat: item.repeat,
      payload: item.id,
    );
    return ok ? RingResult.scheduled : RingResult.notAllowed;
  }
}

/// Undone first, by due time (items without a date last), then done ones.
List<PlanItem> sortPlan(List<PlanItem> items) {
  int byDue(PlanItem a, PlanItem b) {
    if (a.due == null && b.due == null) {
      return a.createdAt.compareTo(b.createdAt);
    }
    if (a.due == null) return 1;
    if (b.due == null) return -1;
    final c = a.due!.compareTo(b.due!);
    if (c != 0) return c;
    if (a.important != b.important) return a.important ? -1 : 1;
    return a.createdAt.compareTo(b.createdAt);
  }

  final open = items.where((i) => !i.done).toList()..sort(byDue);
  final done = items.where((i) => i.done).toList()
    ..sort(
        (a, b) => (b.doneAt ?? b.createdAt).compareTo(a.doneAt ?? a.createdAt));
  return [...open, ...done];
}

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Open items due today or earlier (overdue), or repeating ones.
List<PlanItem> todayItems(List<PlanItem> items, DateTime now) => [
      for (final i in items)
        if (!i.done &&
            i.due != null &&
            (sameDay(i.due!, now) ||
                i.due!.isBefore(now) ||
                (i.repeat != RepeatRule.none && i.hasTime)))
          i,
    ];

/// Open items due after today.
List<PlanItem> upcomingItems(List<PlanItem> items, DateTime now) => [
      for (final i in items)
        if (!i.done &&
            i.due != null &&
            i.repeat == RepeatRule.none &&
            !sameDay(i.due!, now) &&
            i.due!.isAfter(now))
          i,
    ];

/// Open items with no date.
List<PlanItem> somedayItems(List<PlanItem> items) => [
      for (final i in items)
        if (!i.done && i.due == null) i
    ];

bool isOverdue(PlanItem i, DateTime now) {
  final due = i.due;
  if (i.done || due == null || i.repeat != RepeatRule.none) return false;
  if (i.hasTime) return due.isBefore(now);
  return DateTime(due.year, due.month, due.day)
      .isBefore(DateTime(now.year, now.month, now.day));
}
