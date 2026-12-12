import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/planner/phone_calendar.dart';
import 'package:aurix/core/planner/planner.dart';
import 'package:aurix/features/chat/chat_controller.dart';
import 'package:aurix/features/chat/chat_screen.dart';
import 'package:aurix/features/home/home_screen.dart';
import 'package:aurix/features/planner/planner_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/fake_ai.dart';
import '../support/fake_calendar.dart';

final now = DateTime(2026, 12, 11, 10);

FakePhoneCalendar _calendar() => FakePhoneCalendar([
      CalendarEvent(
        title: 'Maths tuition',
        start: DateTime(2026, 12, 11, 16),
        end: DateTime(2026, 12, 11, 17),
        calendar: 'Google',
      ),
      CalendarEvent(
        title: 'Cousin wedding',
        start: DateTime(2026, 12, 13, 19),
        end: DateTime(2026, 12, 13, 23),
      ),
    ]);

Future<void> _flush(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  testWidgets('Planner shows phone calendar events once turned on',
      (tester) async {
    final cal = _calendar();
    await pumpScreen(
      tester,
      const PlannerScreen(),
      calendar: cal,
      extra: [plannerClockProvider.overrideWithValue(() => now)],
    );
    await settle(tester);
    expect(find.byKey(const Key('planner-calendar-offer')), findsOneWidget);
    expect(find.text('Maths tuition'), findsNothing);

    await tester.tap(find.byKey(const Key('planner-calendar-on')));
    await _flush(tester);
    expect(cal.asks, 1);
    expect(find.text('Maths tuition'), findsOneWidget);
    expect(find.textContaining('4:00 PM to 5:00 PM'), findsOneWidget);
    expect(find.text('Today  1'), findsOneWidget);

    await tester.tap(find.byKey(const Key('planner-tab-upcoming')));
    await settle(tester);
    expect(find.text('Cousin wedding'), findsOneWidget);

    await tester.tap(find.byKey(const Key('planner-tab-calendar')));
    await settle(tester);
    expect(find.text('Maths tuition'), findsOneWidget);
    expect(find.byKey(const Key('calendar-empty')), findsNothing);
  });

  testWidgets('If the phone says no, nothing is shown', (tester) async {
    await pumpScreen(
      tester,
      const PlannerScreen(),
      calendar: FakePhoneCalendar(const [], false),
      extra: [plannerClockProvider.overrideWithValue(() => now)],
    );
    await settle(tester);
    await tester.tap(find.byKey(const Key('planner-calendar-on')));
    await _flush(tester);
    expect(find.text('Calendar permission was not given.'), findsOneWidget);
    expect(find.byKey(const Key('planner-calendar-offer')), findsOneWidget);
  });

  testWidgets('Home shows today\'s phone events', (tester) async {
    await pumpScreen(
      tester,
      const HomeScreen(),
      prefs: {...onboardedPrefs, 'planner.phoneCalendar': true},
      calendar: _calendar(),
      extra: [plannerClockProvider.overrideWithValue(() => now)],
    );
    await _flush(tester);
    await scrollTo(tester, find.byKey(const Key('home-events')));
    expect(find.textContaining('1 event in your phone calendar'),
        findsOneWidget);
  });

  testWidgets('"aaj ka plan" in Chat includes phone events', (tester) async {
    await pumpScreen(
      tester,
      const ChatScreen(),
      prefs: {...onboardedPrefs, 'planner.phoneCalendar': true},
      calendar: _calendar(),
      extra: [
        plannerClockProvider.overrideWithValue(() => now),
        clockProvider.overrideWithValue(() => now),
        aiGatewayProvider.overrideWithValue(FakeGateway()),
      ],
    );
    await _flush(tester);
    await tester.enterText(find.byKey(const Key('chat-input')),
        'aaj ka plan kya hai?');
    await tester.pump();
    await tester.tap(find.byKey(const Key('chat-send')));
    await _flush(tester);
    expect(find.textContaining('Maths tuition', findRichText: true),
        findsOneWidget);
  });
}
