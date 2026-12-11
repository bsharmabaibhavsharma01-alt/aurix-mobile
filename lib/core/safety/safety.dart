import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/chat/chat_repository.dart' show appDatabaseProvider;
import '../db/app_database.dart';
import '../settings/settings_controller.dart';

/// How carefully AURIX treats an action.
enum SafetyLevel {
  safe('Safe', 'Does it without asking'),
  askFirst('Ask first', 'Asks you every time'),
  blocked('Blocked', 'Never does it');

  const SafetyLevel(this.label, this.description);

  final String label;
  final String description;
}

/// Things AURIX can (or will later) do for you. Each has a default level
/// and the lowest level it may ever be set to.
enum ActionKind {
  readInfo('Read the time, date and your saved info', Icons.info_outline,
      SafetyLevel.safe, SafetyLevel.safe),
  createReminder('Create reminders and tasks', Icons.alarm_add_outlined,
      SafetyLevel.safe, SafetyLevel.safe),
  setAlarm('Set alarms', Icons.alarm, SafetyLevel.safe, SafetyLevel.safe),
  rememberFacts('Remember facts about you', Icons.psychology_outlined,
      SafetyLevel.safe, SafetyLevel.safe),
  readFiles('Read files you pick', Icons.description_outlined,
      SafetyLevel.askFirst, SafetyLevel.safe),
  openLink('Open web links', Icons.open_in_browser, SafetyLevel.askFirst,
      SafetyLevel.safe),
  deleteData('Delete chats, memories or files', Icons.delete_outline,
      SafetyLevel.askFirst, SafetyLevel.askFirst),
  changeSettings('Change AURIX settings', Icons.settings_outlined,
      SafetyLevel.askFirst, SafetyLevel.askFirst),
  sendMessage('Send messages or emails', Icons.send_outlined,
      SafetyLevel.askFirst, SafetyLevel.askFirst),
  makeCall('Make phone calls', Icons.call_outlined, SafetyLevel.askFirst,
      SafetyLevel.askFirst),
  shareData('Share your data with apps', Icons.share_outlined,
      SafetyLevel.askFirst, SafetyLevel.askFirst),
  payment('Pay or spend money', Icons.currency_rupee, SafetyLevel.blocked,
      SafetyLevel.blocked);

  const ActionKind(this.label, this.icon, this.defaultLevel, this.minLevel);

  final String label;
  final IconData icon;
  final SafetyLevel defaultLevel;

  /// The least careful level allowed. Payment stays Blocked always.
  final SafetyLevel minLevel;

  bool allows(SafetyLevel level) => level.index >= minLevel.index;
}

/// The user's safety choices.
@immutable
class SafetyPolicy {
  const SafetyPolicy({this.levels = const {}, this.emergencyStop = false});

  final Map<ActionKind, SafetyLevel> levels;

  /// Everything is blocked and AI answers stop until turned off.
  final bool emergencyStop;

  SafetyLevel levelOf(ActionKind kind) {
    final chosen = levels[kind] ?? kind.defaultLevel;
    return kind.allows(chosen) ? chosen : kind.minLevel;
  }

  SafetyPolicy copyWith({
    Map<ActionKind, SafetyLevel>? levels,
    bool? emergencyStop,
  }) =>
      SafetyPolicy(
        levels: levels ?? this.levels,
        emergencyStop: emergencyStop ?? this.emergencyStop,
      );
}

/// What the gate decided.
enum GateDecision { allowed, approved, declined, blocked }

/// Asks the user to approve an action; returns true for yes.
typedef ApprovalAsker = Future<bool> Function(ActionKind kind, String detail);

/// One line of the audit log.
@immutable
class AuditRecord {
  const AuditRecord({
    required this.at,
    required this.action,
    required this.level,
    required this.decision,
    this.detail = '',
  });

  final DateTime at;
  final String action;
  final String level;
  final String decision;
  final String detail;
}

abstract interface class AuditLog {
  Future<void> add(AuditRecord record);
  Stream<List<AuditRecord>> watch({int limit = 200});
  Future<void> clear();
}

class DriftAuditLog implements AuditLog {
  DriftAuditLog(this.db);

  final AppDatabase db;

  @override
  Future<void> add(AuditRecord r) => db.into(db.auditEntries).insert(
        AuditEntriesCompanion.insert(
          at: r.at,
          action: r.action,
          level: r.level,
          decision: r.decision,
          detail: Value(r.detail),
        ),
      );

  @override
  Stream<List<AuditRecord>> watch({int limit = 200}) => (db.select(
        db.auditEntries,
      )
            ..orderBy([(e) => OrderingTerm.desc(e.id)])
            ..limit(limit))
          .watch()
          .map(
            (rows) => [
              for (final r in rows)
                AuditRecord(
                  at: r.at,
                  action: r.action,
                  level: r.level,
                  decision: r.decision,
                  detail: r.detail,
                ),
            ],
          );

  @override
  Future<void> clear() => db.delete(db.auditEntries).go();
}

/// Keeps the audit log in memory only (tests).
class MemoryAuditLog implements AuditLog {
  final List<AuditRecord> records = [];
  final _changes = StreamController<void>.broadcast();

  @override
  Future<void> add(AuditRecord record) async {
    records.insert(0, record);
    _changes.add(null);
  }

  @override
  Stream<List<AuditRecord>> watch({int limit = 200}) async* {
    yield records.take(limit).toList();
    await for (final _ in _changes.stream) {
      yield records.take(limit).toList();
    }
  }

  @override
  Future<void> clear() async {
    records.clear();
    _changes.add(null);
  }
}

final auditLogProvider = Provider<AuditLog>(
  (ref) => DriftAuditLog(ref.watch(appDatabaseProvider)),
);

final auditRecordsProvider = StreamProvider<List<AuditRecord>>(
  (ref) => ref.watch(auditLogProvider).watch(),
);

/// Current time for audit entries; tests fix it.
final safetyClockProvider =
    Provider<DateTime Function()>((ref) => DateTime.now);

final safetyProvider =
    NotifierProvider<SafetyController, SafetyPolicy>(SafetyController.new);

/// Keeps the safety policy and checks every action against it.
class SafetyController extends Notifier<SafetyPolicy> {
  static const _kPrefix = 'safety.level.';
  static const _kStop = 'safety.emergencyStop';

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  SafetyPolicy build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final levels = <ActionKind, SafetyLevel>{};
    for (final kind in ActionKind.values) {
      final saved = prefs.getString('$_kPrefix${kind.name}');
      final level =
          SafetyLevel.values.where((l) => l.name == saved).firstOrNull;
      if (level != null) levels[kind] = level;
    }
    return SafetyPolicy(
      levels: levels,
      emergencyStop: prefs.getBool(_kStop) ?? false,
    );
  }

  Future<void> _log(
    String action,
    String level,
    String decision, [
    String detail = '',
  ]) async {
    try {
      await ref.read(auditLogProvider).add(
            AuditRecord(
              at: ref.read(safetyClockProvider)(),
              action: action,
              level: level,
              decision: decision,
              detail: detail,
            ),
          );
    } catch (e) {
      debugPrint('Audit log failed: $e');
    }
  }

  /// Changes an action's level, if that level is allowed for it.
  Future<bool> setLevel(ActionKind kind, SafetyLevel level) async {
    if (!kind.allows(level)) return false;
    state = state.copyWith(levels: {...state.levels, kind: level});
    await _prefs.setString('$_kPrefix${kind.name}', level.name);
    await _log('policy', level.name, 'changed', kind.name);
    return true;
  }

  /// Back to the recommended levels.
  Future<void> resetLevels() async {
    for (final kind in ActionKind.values) {
      await _prefs.remove('$_kPrefix${kind.name}');
    }
    state = state.copyWith(levels: const {});
    await _log('policy', '-', 'reset');
  }

  Future<void> setEmergencyStop(bool on) async {
    state = state.copyWith(emergencyStop: on);
    await _prefs.setBool(_kStop, on);
    await _log('emergencyStop', on ? 'blocked' : 'safe', on ? 'on' : 'off');
  }

  /// Checks an action. Safe actions pass, Ask-first ones ask with [ask],
  /// blocked ones (and everything during an emergency stop) are refused.
  /// Every decision goes to the audit log.
  Future<GateDecision> check(
    ActionKind kind, {
    String detail = '',
    ApprovalAsker? ask,
  }) async {
    final level = state.levelOf(kind);
    GateDecision decision;
    if (state.emergencyStop || level == SafetyLevel.blocked) {
      decision = GateDecision.blocked;
    } else if (level == SafetyLevel.safe) {
      decision = GateDecision.allowed;
    } else {
      final yes = ask == null ? false : await ask(kind, detail);
      decision = yes ? GateDecision.approved : GateDecision.declined;
    }
    await _log(
      kind.name,
      state.emergencyStop ? 'blocked' : level.name,
      decision.name,
      detail,
    );
    return decision;
  }
}

bool passed(GateDecision d) =>
    d == GateDecision.allowed || d == GateDecision.approved;
