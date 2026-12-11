import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/chat/chat_repository.dart';
import '../db/app_database.dart';
import '../planner/reminders.dart';

const everyDay = 127;
const weekdaysOnly = 31;

/// Bit for a DateTime.weekday (1 = Monday … 7 = Sunday).
int dayBit(int weekday) => 1 << (weekday - 1);

String dayKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

@immutable
class Habit {
  const Habit({
    required this.id,
    required this.name,
    required this.createdAt,
    this.days = everyDay,
    this.remindAt,
    this.notifyId = 0,
  });

  final String id;
  final String name;
  final int days;

  /// Minutes after midnight.
  final int? remindAt;
  final int notifyId;
  final DateTime createdAt;

  bool on(DateTime d) => days & dayBit(d.weekday) != 0;

  Habit copyWith({String? name, int? days, int? remindAt, bool clearRemind = false}) =>
      Habit(
        id: id,
        name: name ?? this.name,
        days: days ?? this.days,
        remindAt: clearRemind ? null : (remindAt ?? this.remindAt),
        notifyId: notifyId,
        createdAt: createdAt,
      );

  String get daysLabel => switch (days) {
        everyDay => 'Every day',
        weekdaysOnly => 'Mon to Fri',
        _ => [
            for (var w = 1; w <= 7; w++)
              if (days & dayBit(w) != 0)
                const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][w - 1],
          ].join(', '),
      };
}

@immutable
class Goal {
  const Goal({
    required this.id,
    required this.title,
    required this.createdAt,
    this.why = '',
    this.target,
    this.progress = 0,
  });

  final String id;
  final String title;
  final String why;
  final DateTime? target;

  /// 0 to 100.
  final int progress;
  final DateTime createdAt;

  bool get done => progress >= 100;

  Goal copyWith({String? title, String? why, DateTime? target, bool clearTarget = false, int? progress}) =>
      Goal(
        id: id,
        title: title ?? this.title,
        why: why ?? this.why,
        target: clearTarget ? null : (target ?? this.target),
        progress: (progress ?? this.progress).clamp(0, 100),
        createdAt: createdAt,
      );
}

@immutable
class GoalsState {
  const GoalsState({
    this.habits = const [],
    this.checks = const {},
    this.goals = const [],
  });

  final List<Habit> habits;

  /// habit id → days ticked ("2026-12-11").
  final Map<String, Set<String>> checks;
  final List<Goal> goals;

  bool checked(String habitId, DateTime day) =>
      checks[habitId]?.contains(dayKey(day)) ?? false;

  /// Days in a row the habit was done, counting only its own days. Today
  /// counts once ticked; an unticked today does not break the streak.
  int streak(Habit h, DateTime today) {
    var d = DateTime(today.year, today.month, today.day);
    if (!checked(h.id, d)) d = d.subtract(const Duration(days: 1));
    var n = 0;
    for (var i = 0; i < 400; i++) {
      if (h.on(d)) {
        if (!checked(h.id, d)) break;
        n++;
      }
      d = d.subtract(const Duration(days: 1));
      if (d.isBefore(DateTime(h.createdAt.year, h.createdAt.month, h.createdAt.day))) {
        break;
      }
    }
    return n;
  }

  GoalsState copyWith({
    List<Habit>? habits,
    Map<String, Set<String>>? checks,
    List<Goal>? goals,
  }) =>
      GoalsState(
        habits: habits ?? this.habits,
        checks: checks ?? this.checks,
        goals: goals ?? this.goals,
      );
}

abstract interface class GoalStore {
  Future<GoalsState> load();
  Future<void> putHabit(Habit h);
  Future<void> removeHabit(String id);
  Future<void> setCheck(String habitId, String day, bool on);
  Future<void> putGoal(Goal g);
  Future<void> removeGoal(String id);
}

class DriftGoalStore implements GoalStore {
  DriftGoalStore(this.db);

  final AppDatabase db;

  @override
  Future<GoalsState> load() async {
    final habits = [
      for (final r in await (db.select(db.habits)
            ..orderBy([(h) => OrderingTerm.asc(h.createdAt)]))
          .get())
        Habit(
          id: r.id,
          name: r.name,
          days: r.days,
          remindAt: r.remindAt,
          notifyId: r.notifyId,
          createdAt: r.createdAt,
        ),
    ];
    final checks = <String, Set<String>>{};
    for (final c in await db.select(db.habitChecks).get()) {
      checks.putIfAbsent(c.habitId, () => {}).add(c.day);
    }
    final goals = [
      for (final r in await (db.select(db.goals)
            ..orderBy([(g) => OrderingTerm.asc(g.createdAt)]))
          .get())
        Goal(
          id: r.id,
          title: r.title,
          why: r.why,
          target: r.target,
          progress: r.progress,
          createdAt: r.createdAt,
        ),
    ];
    return GoalsState(habits: habits, checks: checks, goals: goals);
  }

  @override
  Future<void> putHabit(Habit h) => db.into(db.habits).insertOnConflictUpdate(
        HabitsCompanion.insert(
          id: h.id,
          name: h.name,
          days: Value(h.days),
          remindAt: Value(h.remindAt),
          notifyId: Value(h.notifyId),
          createdAt: h.createdAt,
        ),
      );

  @override
  Future<void> removeHabit(String id) async {
    await (db.delete(db.habitChecks)..where((c) => c.habitId.equals(id))).go();
    await (db.delete(db.habits)..where((h) => h.id.equals(id))).go();
  }

  @override
  Future<void> setCheck(String habitId, String day, bool on) => on
      ? db.into(db.habitChecks).insertOnConflictUpdate(
            HabitChecksCompanion.insert(habitId: habitId, day: day),
          )
      : (db.delete(db.habitChecks)
            ..where((c) => c.habitId.equals(habitId) & c.day.equals(day)))
          .go();

  @override
  Future<void> putGoal(Goal g) => db.into(db.goals).insertOnConflictUpdate(
        GoalsCompanion.insert(
          id: g.id,
          title: g.title,
          why: Value(g.why),
          target: Value(g.target),
          progress: Value(g.progress),
          createdAt: g.createdAt,
        ),
      );

  @override
  Future<void> removeGoal(String id) =>
      (db.delete(db.goals)..where((g) => g.id.equals(id))).go();
}

class InMemoryGoalStore implements GoalStore {
  GoalsState data = const GoalsState();

  @override
  Future<GoalsState> load() async => data;

  @override
  Future<void> putHabit(Habit h) async => data = data.copyWith(
        habits: [...data.habits.where((x) => x.id != h.id), h],
      );

  @override
  Future<void> removeHabit(String id) async => data = data.copyWith(
        habits: data.habits.where((x) => x.id != id).toList(),
        checks: {...data.checks}..remove(id),
      );

  @override
  Future<void> setCheck(String habitId, String day, bool on) async {
    final set = {...?data.checks[habitId]};
    on ? set.add(day) : set.remove(day);
    data = data.copyWith(checks: {...data.checks, habitId: set});
  }

  @override
  Future<void> putGoal(Goal g) async => data = data.copyWith(
        goals: [...data.goals.where((x) => x.id != g.id), g],
      );

  @override
  Future<void> removeGoal(String id) async => data = data.copyWith(
        goals: data.goals.where((x) => x.id != id).toList(),
      );
}

final goalStoreProvider = Provider<GoalStore>(
  (ref) => DriftGoalStore(ref.watch(appDatabaseProvider)),
);

final goalsClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final goalsProvider =
    NotifierProvider<GoalsController, GoalsState>(GoalsController.new);

class GoalsController extends Notifier<GoalsState> {
  int _counter = 0;
  Future<void>? _loading;

  GoalStore get _store => ref.read(goalStoreProvider);
  DateTime _now() => ref.read(goalsClockProvider)();

  @override
  GoalsState build() {
    _loading = _load();
    return const GoalsState();
  }

  Future<void> _load() async {
    try {
      final data = await ref.read(goalStoreProvider).load();
      if (ref.mounted) state = data;
    } catch (_) {
      // A closed database leaves goals empty.
    }
  }

  Future<void> ready() => _loading ?? Future<void>.value();

  String _id(String p) {
    _counter++;
    return '$p-${_now().microsecondsSinceEpoch}-$_counter';
  }

  Future<Habit> addHabit(String name, {int days = everyDay, int? remindAt}) async {
    await ready();
    final now = _now();
    _counter++;
    final habit = Habit(
      id: _id('h'),
      name: name.trim(),
      days: days == 0 ? everyDay : days,
      remindAt: remindAt,
      notifyId: (now.millisecondsSinceEpoch ~/ 1000 * 10 + _counter % 10) &
          0x0fffffff,
      createdAt: now,
    );
    state = state.copyWith(habits: [...state.habits, habit]);
    await _store.putHabit(habit);
    await _ring(habit);
    return habit;
  }

  Future<void> updateHabit(Habit habit) async {
    await ready();
    final old = state.habits.where((h) => h.id == habit.id).firstOrNull;
    state = state.copyWith(
      habits: [for (final h in state.habits) h.id == habit.id ? habit : h],
    );
    await _store.putHabit(habit);
    if (old != null) await _cancel(old);
    await _ring(habit);
  }

  Future<void> removeHabit(String id) async {
    await ready();
    final old = state.habits.where((h) => h.id == id).firstOrNull;
    state = state.copyWith(
      habits: state.habits.where((h) => h.id != id).toList(),
      checks: {...state.checks}..remove(id),
    );
    await _store.removeHabit(id);
    if (old != null) await _cancel(old);
  }

  Future<void> toggle(String habitId, DateTime day) async {
    await ready();
    final key = dayKey(day);
    final set = {...?state.checks[habitId]};
    final on = !set.contains(key);
    on ? set.add(key) : set.remove(key);
    state = state.copyWith(checks: {...state.checks, habitId: set});
    await _store.setCheck(habitId, key, on);
  }

  Future<Goal> addGoal(String title, {String why = '', DateTime? target}) async {
    await ready();
    final goal = Goal(
      id: _id('g'),
      title: title.trim(),
      why: why.trim(),
      target: target,
      createdAt: _now(),
    );
    state = state.copyWith(goals: [...state.goals, goal]);
    await _store.putGoal(goal);
    return goal;
  }

  Future<void> updateGoal(Goal goal) async {
    await ready();
    state = state.copyWith(
      goals: [for (final g in state.goals) g.id == goal.id ? goal : g],
    );
    await _store.putGoal(goal);
  }

  Future<void> removeGoal(String id) async {
    await ready();
    state = state.copyWith(goals: state.goals.where((g) => g.id != id).toList());
    await _store.removeGoal(id);
  }

  // A habit with a reminder: daily, Mon to Fri, or one weekly ring per day.
  Future<void> _ring(Habit h) async {
    final at = h.remindAt;
    if (at == null) return;
    final rings = ref.read(reminderSchedulerProvider);
    final now = _now();
    final today = DateTime(now.year, now.month, now.day, at ~/ 60, at % 60);
    if (h.days == everyDay || h.days == weekdaysOnly) {
      await rings.schedule(
        id: h.notifyId,
        title: h.name,
        body: 'Habit reminder',
        at: today,
        repeat: h.days == everyDay ? RepeatRule.daily : RepeatRule.weekdays,
      );
      return;
    }
    for (var w = 1; w <= 7; w++) {
      if (h.days & dayBit(w) == 0) continue;
      var d = today;
      while (d.weekday != w) {
        d = d.add(const Duration(days: 1));
      }
      await rings.schedule(
        id: h.notifyId + w,
        title: h.name,
        body: 'Habit reminder',
        at: d,
        repeat: RepeatRule.weekly,
      );
    }
  }

  Future<void> _cancel(Habit h) async {
    final rings = ref.read(reminderSchedulerProvider);
    await rings.cancel(h.notifyId);
    for (var w = 1; w <= 7; w++) {
      await rings.cancel(h.notifyId + w);
    }
  }
}
