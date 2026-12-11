import 'dart:convert';

import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/research/news.dart';
import 'package:aurix/core/routines/routines.dart';
import 'package:aurix/features/chat/chat_screen.dart';
import 'package:aurix/features/routines/routines_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../support/app_harness.dart';
import '../support/fake_ai.dart';
import '../support/fake_reminders.dart';

const _rss = '<rss><channel>'
    '<item><title>Rain in Delhi - NDTV</title>'
    '<link>https://news.google.com/a</link></item>'
    '</channel></rss>';

final _news = newsServiceProvider.overrideWithValue(NewsService(MockClient(
  (_) async => http.Response.bytes(utf8.encode(_rss), 200),
)));

String _saved(List<Routine> rs) =>
    jsonEncode([for (final r in rs) r.toJson()]);

const _study = Routine(
  id: 'r-study',
  name: 'Study session',
  steps: [
    RoutineStep(StepKind.say, "Let's focus."),
    RoutineStep(StepKind.addTask, 'Chapter 5 notes'),
    RoutineStep(StepKind.open, 'planner'),
  ],
);

/// Lets work that mixes real and test time finish.
Future<void> _flush(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  testWidgets('Start a routine from the Morning template and run it',
      (tester) async {
    final rings = FakeReminderScheduler();
    await pumpAurixApp(tester, reminders: rings, extra: [_news]);
    await tester.tap(find.byKey(const Key('tab-more')));
    await settle(tester);
    await scrollTo(tester, find.byKey(const Key('more-routines')));
    await tester.tap(find.byKey(const Key('more-routines')));
    await settle(tester);
    expect(find.byKey(const Key('routines-empty')), findsOneWidget);

    await tester.tap(find.byKey(const Key('routines-add')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('routine-template-0')));
    await settle(tester);
    expect(find.byKey(const Key('screen-routine-editor')), findsOneWidget);
    expect(find.text('Morning'), findsOneWidget);
    expect(find.byKey(const Key('routine-step-3')), findsOneWidget);
    await tester.tap(find.byKey(const Key('routine-speak')));
    await tester.tap(find.byKey(const Key('routine-save')));
    await settle(tester);

    expect(find.textContaining('Every day at 7:00 AM'), findsOneWidget);
    expect(rings.scheduled.values.single.title, 'Morning');

    final run = find.byWidgetPredicate(
      (w) => w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('routine-run-'),
    );
    await tester.tap(run);
    await _flush(tester);
    expect(find.byKey(const Key('screen-routine-run')), findsOneWidget);
    expect(find.text('Good morning! Here is your day.'), findsOneWidget);
    expect(find.textContaining('Nothing is planned'), findsOneWidget);
    expect(find.textContaining('Rain in Delhi'), findsOneWidget);
    expect(find.byKey(const Key('routine-finished')), findsOneWidget);
  });

  testWidgets('Build a routine from scratch with your own steps',
      (tester) async {
    await pumpScreen(tester, const RoutinesScreen());
    await tester.tap(find.byKey(const Key('routines-add')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('routine-template-blank')));
    await settle(tester);
    final save = tester.widget<TextButton>(find.byKey(const Key('routine-save')));
    expect(save.onPressed, isNull, reason: 'needs a name and a step');

    await tester.enterText(find.byKey(const Key('routine-name')), 'Gym');
    await tester.tap(find.byKey(const Key('routine-add-step')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('step-text')), 'Water bottle');
    await tester.pump();
    await tester.tap(find.byKey(const Key('step-add')));
    await settle(tester);
    expect(find.text('Say: "Water bottle"'), findsOneWidget);

    // A second step: open a screen.
    await tester.tap(find.byKey(const Key('routine-add-step')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('step-kind')));
    await settle(tester);
    await tester.tap(find.text('Open a screen').last);
    await settle(tester);
    await tester.tap(find.byKey(const Key('step-add')));
    await settle(tester);
    expect(find.text('Open Planner'), findsOneWidget);

    await tester.tap(find.byKey(const Key('routine-step-remove-0')));
    await settle(tester);
    expect(find.text('Say: "Water bottle"'), findsNothing);
    await tester.tap(find.byKey(const Key('routine-save')));
    await settle(tester);
    expect(find.text('Gym'), findsOneWidget);
    expect(find.textContaining('When you ask · 1 step'), findsOneWidget);
  });

  testWidgets('Deleting a routine asks first', (tester) async {
    await pumpScreen(
      tester,
      const RoutinesScreen(),
      prefs: {...onboardedPrefs, 'routines.v1': _saved([_study])},
    );
    await settle(tester);
    expect(find.text('Study session'), findsOneWidget);
    await tester.tap(find.byKey(const Key('routine-delete-r-study')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('gate-confirm')));
    await settle(tester);
    expect(find.text('Study session'), findsNothing);
  });

  testWidgets('"start study session" in Chat runs it there', (tester) async {
    await pumpScreen(
      tester,
      const ChatScreen(),
      prefs: {...onboardedPrefs, 'routines.v1': _saved([_study])},
      extra: [aiGatewayProvider.overrideWithValue(FakeGateway())],
    );
    await tester.pump();
    await tester.enterText(
        find.byKey(const Key('chat-input')), 'start study session');
    await tester.pump();
    await tester.tap(find.byKey(const Key('chat-send')));
    await _flush(tester);
    expect(find.textContaining("Let's focus.", findRichText: true),
        findsOneWidget);
    expect(find.textContaining('Chapter 5 notes', findRichText: true),
        findsOneWidget);
    expect(find.textContaining('Next: Open Planner', findRichText: true),
        findsOneWidget);
  });

  testWidgets('Tapping the daily notification opens and runs the routine',
      (tester) async {
    final rings = FakeReminderScheduler();
    await pumpAurixApp(
      tester,
      reminders: rings,
      prefs: {...onboardedPrefs, 'routines.v1': _saved([_study])},
    );
    rings.tap(routinePayload('r-study'), 'done');
    await settle(tester);
    expect(find.byKey(const Key('screen-routine-run')), findsNothing,
        reason: 'only a tap on the notification itself opens it');
    rings.tap(routinePayload('r-study'), null);
    await _flush(tester);
    expect(find.byKey(const Key('screen-routine-run')), findsOneWidget);
    expect(find.text("Let's focus."), findsOneWidget);
    await tester.tap(find.byKey(const Key('routine-open-2')));
    await settle(tester);
    expect(find.byKey(const Key('screen-routine-run')), findsNothing);
  });

  testWidgets('A deleted routine says so', (tester) async {
    await pumpScreen(tester, const RoutineRunScreen(routineId: 'gone'));
    expect(find.byKey(const Key('routine-missing')), findsOneWidget);
  });
}
