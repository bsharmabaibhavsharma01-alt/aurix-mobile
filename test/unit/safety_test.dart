import 'package:aurix/core/db/app_database.dart';
import 'package:aurix/core/safety/safety.dart';
import 'package:aurix/core/settings/settings_controller.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<(ProviderContainer, MemoryAuditLog)> _setup([
  Map<String, Object> prefs = const {},
]) async {
  SharedPreferences.setMockInitialValues(prefs);
  final p = await SharedPreferences.getInstance();
  final log = MemoryAuditLog();
  final c = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(p),
      auditLogProvider.overrideWithValue(log),
      safetyClockProvider.overrideWithValue(() => DateTime(2026, 12, 11, 9)),
    ],
  );
  addTearDown(c.dispose);
  return (c, log);
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('Recommended levels; payment is always blocked', () {
    const policy = SafetyPolicy();
    expect(policy.levelOf(ActionKind.createReminder), SafetyLevel.safe);
    expect(policy.levelOf(ActionKind.sendMessage), SafetyLevel.askFirst);
    expect(policy.levelOf(ActionKind.payment), SafetyLevel.blocked);
    // A saved level below the minimum is ignored.
    const tampered = SafetyPolicy(levels: {
      ActionKind.payment: SafetyLevel.safe,
      ActionKind.deleteData: SafetyLevel.safe,
    });
    expect(tampered.levelOf(ActionKind.payment), SafetyLevel.blocked);
    expect(tampered.levelOf(ActionKind.deleteData), SafetyLevel.askFirst);
  });

  test('Levels can be raised but never set below the minimum', () async {
    final (c, log) = await _setup();
    final ctrl = c.read(safetyProvider.notifier);
    expect(
        await ctrl.setLevel(ActionKind.sendMessage, SafetyLevel.safe), isFalse);
    expect(
        await ctrl.setLevel(ActionKind.openLink, SafetyLevel.blocked), isTrue);
    expect(c.read(safetyProvider).levelOf(ActionKind.openLink),
        SafetyLevel.blocked);
    expect(log.records.first.action, 'policy');
    await ctrl.resetLevels();
    expect(c.read(safetyProvider).levelOf(ActionKind.openLink),
        SafetyLevel.askFirst);
  });

  test('Safe passes, Ask first asks, Blocked refuses; all are logged',
      () async {
    final (c, log) = await _setup();
    final ctrl = c.read(safetyProvider.notifier);
    var asked = 0;
    Future<bool> yes(ActionKind _, String __) async {
      asked++;
      return true;
    }

    expect(await ctrl.check(ActionKind.createReminder, ask: yes),
        GateDecision.allowed);
    expect(asked, 0);
    expect(await ctrl.check(ActionKind.sendMessage, ask: yes),
        GateDecision.approved);
    expect(asked, 1);
    expect(
      await ctrl.check(ActionKind.sendMessage, ask: (_, __) async => false),
      GateDecision.declined,
    );
    expect(
        await ctrl.check(ActionKind.payment, ask: yes), GateDecision.blocked);
    expect(asked, 1);
    // No way to ask means no.
    expect(await ctrl.check(ActionKind.makeCall), GateDecision.declined);
    expect(log.records.map((r) => r.decision).toList(),
        ['declined', 'blocked', 'declined', 'approved', 'allowed']);
  });

  test('Emergency stop blocks even safe actions, and survives a restart',
      () async {
    final (c, log) = await _setup();
    await c.read(safetyProvider.notifier).setEmergencyStop(true);
    expect(
      await c.read(safetyProvider.notifier).check(ActionKind.readInfo),
      GateDecision.blocked,
    );
    expect(log.records.last.action, 'emergencyStop');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('safety.emergencyStop'), isTrue);
  });

  test('The audit log is kept in the database', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final log = DriftAuditLog(db);
    await log.add(AuditRecord(
      at: DateTime(2026, 12, 11, 9),
      action: 'sendMessage',
      level: 'askFirst',
      decision: 'declined',
      detail: 'Message to Rahul',
    ));
    await log.add(AuditRecord(
      at: DateTime(2026, 12, 11, 10),
      action: 'payment',
      level: 'blocked',
      decision: 'blocked',
    ));
    final rows = await log.watch().first;
    expect(rows.map((r) => r.action), ['payment', 'sendMessage']);
    expect(rows.last.detail, 'Message to Rahul');
    await log.clear();
    expect(await log.watch().first, isEmpty);
  });
}
