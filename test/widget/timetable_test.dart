import 'dart:convert';

import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/planner/planner.dart';
import 'package:aurix/core/study/flashcards.dart';
import 'package:aurix/core/study/timetable.dart';
import 'package:aurix/features/chat/chat_controller.dart';
import 'package:aurix/features/chat/chat_screen.dart';
import 'package:aurix/features/home/home_screen.dart';
import 'package:aurix/features/study/study_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/fake_ai.dart';

// Monday 14 December 2026, 9:00 AM.
final now = DateTime(2026, 12, 14, 9);

final _saved = jsonEncode([
  {'id': 't1', 'weekday': 1, 'start': 480, 'end': 520, 'subject': 'Maths'},
  {'id': 't2', 'weekday': 1, 'start': 520, 'end': 560, 'subject': 'English'},
  {'id': 't3', 'weekday': 2, 'start': 480, 'end': 520, 'subject': 'Hindi'},
]);

Future<void> _scrollTo(WidgetTester tester, Key key) async {
  await tester.scrollUntilVisible(find.byKey(key), 200,
      scrollable: find.byType(Scrollable).first);
  await tester.pump();
}

void main() {
  testWidgets('Add classes, see clashes, copy a day and remove one',
      (tester) async {
    await pumpScreen(
      tester,
      const StudyScreen(),
      extra: [studyClockProvider.overrideWithValue(() => now)],
    );
    await settle(tester);
    await _scrollTo(tester, const Key('timetable-add'));
    expect(find.byKey(const Key('timetable-empty')), findsOneWidget);

    Future<void> addClass(String subject, String from, String to) async {
      await tester.tap(find.byKey(const Key('timetable-add')));
      await settle(tester);
      await tester.enterText(
          find.byKey(const Key('timetable-subject')), subject);
      await tester.enterText(find.byKey(const Key('timetable-start')), from);
      await tester.enterText(find.byKey(const Key('timetable-end')), to);
      await tester.pump();
      await tester.tap(find.byKey(const Key('timetable-save')));
      await settle(tester);
    }

    // A bad time is explained and cannot be saved.
    await tester.tap(find.byKey(const Key('timetable-add')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('timetable-subject')), 'X');
    await tester.enterText(find.byKey(const Key('timetable-start')), '9:00');
    await tester.enterText(find.byKey(const Key('timetable-end')), '8:00');
    await tester.pump();
    expect(find.byKey(const Key('timetable-problem')), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(find.byKey(const Key('timetable-save')))
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('Cancel'));
    await settle(tester);

    await addClass('Maths', '8:00', '8:40');
    await addClass('English', '8:40', '9:20');
    expect(find.text('Maths'), findsOneWidget);
    expect(find.textContaining('now'), findsOneWidget,
        reason: 'English is on at 9 AM');
    await addClass('Art', '8:30', '9:00');
    expect(find.textContaining('overlaps'), findsWidgets);

    await tester.tap(find.byKey(const Key('timetable-copy')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('timetable-copy-2')).last);
    await settle(tester);
    expect(find.text('Copied 3 classes to Tuesday.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('timetable-day-2')));
    await settle(tester);
    expect(find.text('Art'), findsOneWidget);

    await tester.tap(find.byKey(const Key('timetable-day-3')));
    await settle(tester);
    expect(find.text('No classes on Wednesday.'), findsOneWidget);
  });

  testWidgets('Home shows the class going on now', (tester) async {
    await pumpScreen(
      tester,
      const HomeScreen(),
      prefs: {...onboardedPrefs, TimetableController.key: _saved},
      extra: [plannerClockProvider.overrideWithValue(() => now)],
    );
    await settle(tester);
    expect(find.text('🏫 Now: English until 9:20 AM'), findsOneWidget);
  });

  testWidgets('Home shows tomorrow\'s first class in the evening',
      (tester) async {
    await pumpScreen(
      tester,
      const HomeScreen(),
      prefs: {...onboardedPrefs, TimetableController.key: _saved},
      extra: [
        plannerClockProvider
            .overrideWithValue(() => DateTime(2026, 12, 14, 19)),
      ],
    );
    await settle(tester);
    expect(find.text('🏫 Next class: Hindi tomorrow at 8:00 AM'),
        findsOneWidget);
  });

  testWidgets('"kal ka timetable" lists tomorrow\'s classes', (tester) async {
    await pumpScreen(
      tester,
      const ChatScreen(),
      prefs: {...onboardedPrefs, TimetableController.key: _saved},
      extra: [
        clockProvider.overrideWithValue(() => now),
        aiGatewayProvider.overrideWithValue(FakeGateway()),
      ],
    );
    await tester.enterText(
        find.byKey(const Key('chat-input')), 'kal ka timetable?');
    await tester.pump();
    await tester.tap(find.byKey(const Key('chat-send')));
    await settle(tester);
    expect(find.textContaining('Tuesday', findRichText: true), findsWidgets);
    expect(find.textContaining('8:00 AM: Hindi', findRichText: true),
        findsWidgets);
  });

  testWidgets('"next class?" says what is on now and what comes next',
      (tester) async {
    await pumpScreen(
      tester,
      const ChatScreen(),
      prefs: {...onboardedPrefs, TimetableController.key: _saved},
      extra: [
        clockProvider.overrideWithValue(() => now),
        aiGatewayProvider.overrideWithValue(FakeGateway()),
      ],
    );
    await tester.enterText(
        find.byKey(const Key('chat-input')), 'next class kaunsi hai?');
    await tester.pump();
    await tester.tap(find.byKey(const Key('chat-send')));
    await settle(tester);
    expect(find.textContaining('English', findRichText: true), findsWidgets);
    expect(find.textContaining('Hindi', findRichText: true), findsWidgets);
  });
}
