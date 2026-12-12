import 'dart:ui' show PlatformDispatcher;

import 'package:aurix/core/diagnostics/problem_log.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences prefs;
  var now = DateTime(2026, 12, 11, 22);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  test('Keeps the newest problems, short, with where they came from',
      () async {
    final log = ProblemLog(prefs, clock: () => now);
    await log.add(
      StateError('x' * 600),
      StackTrace.fromString(
        '#0 foo (package:flutter/src/a.dart:1)\n'
        '#1 bar (package:aurix/features/chat/chat_controller.dart:42:7)\n'
        '#2 baz (dart:async)',
      ),
    );
    final p = log.all().single;
    expect(p.message.length, lessThan(420));
    expect(p.message, endsWith('…'));
    expect(p.where, contains('chat_controller.dart:42'));
    expect(p.where, isNot(contains('flutter/src')));

    for (var i = 0; i < 40; i++) {
      now = now.add(const Duration(minutes: 1));
      await log.add('problem $i');
    }
    expect(log.all(), hasLength(ProblemLog.maxProblems));
    expect(log.all().first.message, 'problem 39', reason: 'newest first');

    final report = log.report();
    expect(report, startsWith('AURIX problem report'));
    expect(report, contains('30 problems'));
    expect(report, contains('problem 39'));

    await log.clear();
    expect(log.all(), isEmpty);
    expect(log.report(), contains('0 problems'));
  });

  test('A damaged log reads as empty, and odd entries are skipped', () async {
    await prefs.setString('problems.v1', 'not json');
    expect(ProblemLog(prefs).all(), isEmpty);
    await prefs.setString('problems.v1',
        '[{"at":"2026-12-11T10:00:00","message":"ok"},{"at":"no"},7]');
    expect(ProblemLog(prefs).all().single.message, 'ok');
  });

  test('Uncaught errors are recorded and AURIX keeps running', () async {
    final log = ProblemLog(prefs);
    final oldFlutter = FlutterError.onError;
    final oldPlatform = PlatformDispatcher.instance.onError;
    addTearDown(() {
      FlutterError.onError = oldFlutter;
      PlatformDispatcher.instance.onError = oldPlatform;
    });
    FlutterError.onError = (_) {};
    recordUncaughtErrors(log);
    FlutterError.onError!(FlutterErrorDetails(exception: Exception('boom')));
    expect(PlatformDispatcher.instance.onError!(
        Exception('async boom'), StackTrace.empty), isTrue);
    await Future<void>.delayed(Duration.zero);
    final messages = log.all().map((p) => p.message).join(' ');
    expect(messages, contains('boom'));
    expect(messages, contains('async boom'));
  });
}
