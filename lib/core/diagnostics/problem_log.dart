import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/build_info.dart';
import '../settings/settings_controller.dart';

/// One thing that went wrong inside AURIX.
@immutable
class Problem {
  const Problem({required this.at, required this.message, this.where = ''});

  final DateTime at;
  final String message;

  /// The first lines of the stack trace: which part of AURIX failed.
  final String where;

  Map<String, Object?> toJson() =>
      {'at': at.toIso8601String(), 'message': message, 'where': where};

  static Problem? fromJson(Object? j) {
    if (j is! Map) return null;
    final at = DateTime.tryParse(j['at'] as String? ?? '');
    final message = j['message'] as String?;
    if (at == null || message == null) return null;
    return Problem(at: at, message: message, where: j['where'] as String? ?? '');
  }
}

/// Keeps the last [maxProblems] errors on this phone only, so a phone test
/// can show what broke. Nothing is sent anywhere.
class ProblemLog {
  ProblemLog(this._prefs, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  static const _key = 'problems.v1';
  static const maxProblems = 30;

  final SharedPreferences _prefs;
  final DateTime Function() _clock;
  final _changes = ValueNotifier<int>(0);

  /// Bumps when the log changes, for screens that show it.
  ValueListenable<int> get changes => _changes;

  List<Problem> all() {
    final raw = _prefs.getString(_key);
    if (raw == null) return const [];
    try {
      return (jsonDecode(raw) as List)
          .map(Problem.fromJson)
          .whereType<Problem>()
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> add(Object error, [StackTrace? stack]) async {
    var message = error.toString().trim();
    if (message.length > 400) message = '${message.substring(0, 400)}…';
    final where = (stack?.toString() ?? '')
        .split('\n')
        .where((l) => l.contains('package:aurix/'))
        .take(4)
        .map((l) => l.replaceAll(RegExp(r'\s+'), ' ').trim())
        .join('\n');
    final list = [
      Problem(at: _clock(), message: message, where: where),
      ...all(),
    ].take(maxProblems);
    await _prefs.setString(
      _key,
      jsonEncode([for (final p in list) p.toJson()]),
    );
    _changes.value++;
  }

  Future<void> clear() async {
    await _prefs.remove(_key);
    _changes.value++;
  }

  /// A plain-text report to send to whoever is helping test AURIX.
  String report() {
    final problems = all();
    final lines = [
      'AURIX problem report',
      'Version ${BuildInfo.version} (build ${BuildInfo.buildNumber}, '
          'Day ${BuildInfo.devDay})',
      'Phone: ${_platform()}',
      '${problems.length} problem${problems.length == 1 ? '' : 's'}',
      '',
      for (final p in problems) ...[
        '[${p.at.toIso8601String()}] ${p.message}',
        if (p.where.isNotEmpty) p.where,
        '',
      ],
    ];
    return lines.join('\n').trim();
  }

  static String _platform() {
    if (kIsWeb) return 'web';
    try {
      return '${Platform.operatingSystem} ${Platform.operatingSystemVersion}';
    } catch (_) {
      return 'unknown';
    }
  }
}

final problemLogProvider = Provider<ProblemLog>(
  (ref) => ProblemLog(ref.watch(sharedPreferencesProvider)),
);

/// Records errors AURIX did not catch. Called once from main().
void recordUncaughtErrors(ProblemLog log) {
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    previous?.call(details);
    log.add(details.exception, details.stack);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    log.add(error, stack);
    // Handled: keep AURIX running instead of closing it.
    return true;
  };
}
