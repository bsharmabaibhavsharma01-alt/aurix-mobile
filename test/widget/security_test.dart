import 'dart:convert';

import 'package:aurix/core/goals/goals.dart';
import 'package:aurix/core/memory/memory.dart';
import 'package:aurix/core/planner/planner.dart';
import 'package:aurix/core/study/exams.dart';
import 'package:aurix/core/study/flashcards.dart';
import 'package:aurix/core/study/marks.dart';
import 'package:aurix/core/study/timetable.dart';
import 'package:aurix/features/home/home_screen.dart';
import 'package:aurix/features/settings/my_data.dart';
import 'package:aurix/features/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/fake_files.dart';
import '../support/fake_lock.dart';

final Finder _list = find
    .descendant(
      of: find.byKey(const Key('settings-list')),
      matching: find.byType(Scrollable),
    )
    .first;

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(SettingsScreen)));

Future<void> _seed(WidgetTester tester) async {
  final c = _container(tester);
  await tester.runAsync(() async {
    await c.read(memoriesProvider.notifier).add('My exam starts on 4 January');
    final planner = c.read(plannerProvider.notifier);
    await planner.add(planner.draft('Revise physics'));
    final study = c.read(flashcardsProvider.notifier);
    final deck = await study.addDeck('Chemistry');
    await study.addCards(deck.id, [('H2O', 'Water')]);
    await c.read(goalsProvider.notifier).addHabit('Read 20 pages');
    await c.read(goalsProvider.notifier).addGoal('Score 95%');
    await c.read(examsProvider.notifier).add('English', DateTime(2027, 1, 4));
    await c.read(timetableProvider.notifier).add('Maths', 1, 480, 520);
    await c.read(marksProvider.notifier).add('Maths', 42, 50);
  });
  await tester.pump();
}

/// Lets work that mixes real and test time finish.
Future<void> _flush(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  testWidgets('App lock turns on after the phone confirms the owner',
      (tester) async {
    final auth = FakeDeviceAuth();
    await pumpScreen(tester, const SettingsScreen(), lock: auth);
    await scrollTo(tester, find.byKey(const Key('lock-enabled')),
        scrollable: _list);

    auth.passes = false;
    await tester.tap(find.byKey(const Key('lock-enabled')));
    await settle(tester);
    expect(find.textContaining('could not confirm'), findsOneWidget);
    expect(find.byKey(const Key('lock-after-oneMinute')), findsNothing);

    auth.passes = true;
    await tester.tap(find.byKey(const Key('lock-enabled')));
    await settle(tester);
    expect(find.text('App lock is on.'), findsOneWidget);
    await scrollTo(tester, find.byKey(const Key('lock-after-oneMinute')),
        scrollable: _list);
    await tester.tap(find.byKey(const Key('lock-after-oneMinute')));
    await settle(tester);
    final chip = tester.widget<ChoiceChip>(
      find.byKey(const Key('lock-after-oneMinute')),
    );
    expect(chip.selected, isTrue);
  });

  testWidgets('A phone with no screen lock is told to set one first',
      (tester) async {
    await pumpScreen(
      tester,
      const SettingsScreen(),
      lock: FakeDeviceAuth(hasLock: false),
    );
    await scrollTo(tester, find.byKey(const Key('lock-enabled')),
        scrollable: _list);
    await tester.tap(find.byKey(const Key('lock-enabled')));
    await settle(tester);
    expect(find.textContaining('Set a screen lock'), findsOneWidget);
  });

  testWidgets('A locked app shows the lock screen until unlocked',
      (tester) async {
    final auth = FakeDeviceAuth(passes: false);
    await pumpAurixApp(
      tester,
      prefs: {...onboardedPrefs, 'lock.enabled': true},
      lock: auth,
    );
    expect(find.byKey(const Key('lock-screen')), findsOneWidget);
    expect(auth.asked, isNotEmpty, reason: 'asks by itself once');
    expect(find.byType(HomeScreen).hitTestable(), findsNothing);

    auth.passes = true;
    await tester.tap(find.byKey(const Key('lock-unlock')));
    await settle(tester);
    expect(find.byKey(const Key('lock-screen')), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);

    // Going to the background locks it again (default: right away).
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(find.byKey(const Key('lock-screen')), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(find.byKey(const Key('lock-screen')), findsNothing,
        reason: 'asked by itself again and the fake passed');
  });

  testWidgets('Copy out my data shares a readable copy without keys',
      (tester) async {
    final sharer = RecordingSharer();
    await pumpScreen(tester, const SettingsScreen(), sharer: sharer);
    await _seed(tester);
    await scrollTo(tester, find.byKey(const Key('data-export')),
        scrollable: _list);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('data-export')));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await settle(tester);
    // Sharing asks first by default.
    if (find.byKey(const Key('gate-confirm')).evaluate().isNotEmpty) {
      await tester.tap(find.byKey(const Key('gate-confirm')));
      await settle(tester);
    }
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();
    expect(sharer.files, hasLength(1));
    final (name, bytes) = sharer.files.single;
    expect(name, matches(RegExp(r'^aurix-backup-\d{4}-\d{2}-\d{2}\.json$')));
    final text = utf8.decode(bytes);
    final data = jsonDecode(text) as Map<String, Object?>;
    expect(data['app'], 'AURIX');
    expect(jsonEncode(data['memories']), contains('4 January'));
    expect(jsonEncode(data['planner']), contains('Revise physics'));
    expect(jsonEncode(data['study']), contains('Water'));
    expect(jsonEncode(data['habits']), contains('Read 20 pages'));
    expect(jsonEncode(data['goals']), contains('Score 95%'));
    expect(text.toLowerCase(), isNot(contains('api')));
  });

  testWidgets('Restore from a copy brings everything back once',
      (tester) async {
    final picker = FakeFilePicker();
    await pumpScreen(tester, const SettingsScreen(), files: picker);
    await _seed(tester);
    final c = _container(tester);
    String? copy;
    c.read(myDataProvider).export().then((v) => copy = v);
    await _flush(tester);
    expect(copy, isNotNull);
    var wiped = false;
    c.read(myDataProvider).wipe().then((_) => wiped = true);
    await _flush(tester);
    expect(wiped, isTrue);
    expect(c.read(memoriesProvider), isEmpty);

    picker.queue.add(textFile('aurix-backup.json', copy!));
    await scrollTo(tester, find.byKey(const Key('data-restore')),
        scrollable: _list);
    await tester.tap(find.byKey(const Key('data-restore')));
    await _flush(tester);
    expect(find.textContaining('1 memories, 1 open tasks'), findsOneWidget);
    await tester.tap(find.byKey(const Key('restore-confirm')));
    await _flush(tester);
    expect(c.read(memoriesProvider), hasLength(1));
    expect(c.read(plannerProvider).single.title, 'Revise physics');
    expect(c.read(flashcardsProvider).decks.single.name, 'Chemistry');
    expect(c.read(flashcardsProvider).cards.single.back, 'Water');
    expect(c.read(goalsProvider).habits.single.name, 'Read 20 pages');
    expect(c.read(goalsProvider).goals.single.title, 'Score 95%');
    expect(c.read(examsProvider).single.subject, 'English');
    expect(c.read(timetableProvider).single.start, 480);
    expect(c.read(marksProvider).single.got, 42);
    expect(find.text('Restored 9 items.'), findsOneWidget);

    // The same copy again adds nothing twice.
    picker.queue.add(textFile('aurix-backup.json', copy!));
    await tester.tap(find.byKey(const Key('data-restore')));
    await _flush(tester);
    await tester.tap(find.byKey(const Key('restore-confirm')));
    await _flush(tester);
    expect(c.read(plannerProvider), hasLength(1));
    expect(c.read(flashcardsProvider).cards, hasLength(1));
    expect(find.text('Nothing new: all of it was already here.'),
        findsOneWidget);
  });

  testWidgets('Restore says so when the file is not an AURIX copy',
      (tester) async {
    final picker = FakeFilePicker([textFile('notes.json', '{"a": 1}')]);
    await pumpScreen(tester, const SettingsScreen(), files: picker);
    await scrollTo(tester, find.byKey(const Key('data-restore')),
        scrollable: _list);
    await tester.tap(find.byKey(const Key('data-restore')));
    await _flush(tester);
    expect(find.text('That file is not an AURIX data copy.'), findsOneWidget);
    expect(find.byKey(const Key('restore-confirm')), findsNothing);
  });

  testWidgets('Delete everything asks with counts, then wipes it all',
      (tester) async {
    await pumpScreen(tester, const SettingsScreen());
    await _seed(tester);
    await scrollTo(tester, find.byKey(const Key('data-wipe')),
        scrollable: _list);
    await tester.tap(find.byKey(const Key('data-wipe')));
    await _flush(tester);
    expect(find.textContaining('1 memories'), findsOneWidget);
    expect(find.textContaining('2 habits and goals'), findsOneWidget);

    await tester.tap(find.byKey(const Key('gate-cancel')));
    await settle(tester);
    final c = _container(tester);
    expect(c.read(memoriesProvider), hasLength(1));

    await tester.tap(find.byKey(const Key('data-wipe')));
    await _flush(tester);
    await tester.tap(find.byKey(const Key('gate-confirm')));
    await _flush(tester);
    expect(c.read(memoriesProvider), isEmpty);
    expect(c.read(plannerProvider), isEmpty);
    expect(c.read(flashcardsProvider).decks, isEmpty);
    expect(c.read(flashcardsProvider).cards, isEmpty);
    expect(c.read(goalsProvider).habits, isEmpty);
    expect(c.read(goalsProvider).goals, isEmpty);
    expect(c.read(examsProvider), isEmpty);
    expect(c.read(timetableProvider), isEmpty);
    expect(c.read(marksProvider), isEmpty);
    expect(find.text('Everything is deleted.'), findsOneWidget);
  });

  testWidgets('Hide in recent apps switches on', (tester) async {
    await pumpScreen(tester, const SettingsScreen());
    await scrollTo(tester, find.byKey(const Key('lock-hide-recents')),
        scrollable: _list);
    await tester.tap(find.byKey(const Key('lock-hide-recents')));
    await settle(tester);
    final tile = tester.widget<SwitchListTile>(
      find.byKey(const Key('lock-hide-recents')),
    );
    expect(tile.value, isTrue);
  });
}
