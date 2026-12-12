import 'package:aurix/core/planner/phone_calendar.dart';
import 'package:aurix/core/planner/planner.dart';
import 'package:aurix/core/settings/settings_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_calendar.dart';

final now = DateTime(2026, 12, 12, 9);

void main() {
  test('Events land on the right days, all-day ones included', () {
    final meeting = CalendarEvent(
      title: 'Maths class',
      start: DateTime(2026, 12, 12, 16),
      end: DateTime(2026, 12, 12, 17, 30),
    );
    expect(meeting.on(now), isTrue);
    expect(meeting.on(now.add(const Duration(days: 1))), isFalse);
    expect(eventTime(meeting), '4:00 PM to 5:30 PM');

    // Android: all-day at UTC midnight, end is the next day.
    final holiday = CalendarEvent(
      title: 'Holiday',
      start: DateTime.utc(2026, 12, 25).toLocal(),
      end: DateTime.utc(2026, 12, 26).toLocal(),
      allDay: true,
    );
    expect(holiday.on(DateTime(2026, 12, 25, 10)), isTrue);
    expect(holiday.on(DateTime(2026, 12, 26, 10)), isFalse);
    expect(holiday.on(DateTime(2026, 12, 24, 10)), isFalse);
    expect(eventTime(holiday), 'All day');

    // iPhone: all-day at local midnight.
    final trip = CalendarEvent(
      title: 'Trip',
      start: DateTime(2026, 12, 20),
      end: DateTime(2026, 12, 22),
      allDay: true,
    );
    expect(trip.on(DateTime(2026, 12, 21, 12)), isTrue);
    expect(trip.on(DateTime(2026, 12, 22, 12)), isFalse);

    // An event that runs past midnight touches both days.
    final night = CalendarEvent(
      title: 'Night train',
      start: DateTime(2026, 12, 12, 22),
      end: DateTime(2026, 12, 13, 6),
    );
    expect(night.on(DateTime(2026, 12, 13)), isTrue);
  });

  test('Reads event maps from the phone and skips bad ones', () {
    final e = CalendarEvent.fromMap({
      'title': '  ',
      'start': DateTime(2026, 12, 12, 10).millisecondsSinceEpoch,
      'end': DateTime(2026, 12, 12, 11).millisecondsSinceEpoch,
      'allDay': false,
      'calendar': 'Google',
    })!;
    expect(e.title, '(No title)');
    expect(e.calendar, 'Google');
    expect(CalendarEvent.fromMap({'title': 'x'}), isNull);
    expect(CalendarEvent.fromMap('x'), isNull);
  });

  test('Turning it on asks once, loads events, and is remembered', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final cal = FakePhoneCalendar([
      CalendarEvent(
        title: 'Maths class',
        start: DateTime(2026, 12, 12, 16),
        end: DateTime(2026, 12, 12, 17),
      ),
    ], false);
    final c = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      phoneCalendarProvider.overrideWithValue(cal),
      plannerClockProvider.overrideWithValue(() => now),
    ]);
    addTearDown(c.dispose);
    final ctrl = c.read(phoneEventsProvider.notifier);
    expect(await ctrl.setEnabled(true), isFalse, reason: 'phone said no');
    expect(c.read(phoneEventsProvider).enabled, isFalse);

    cal.allowed = true;
    expect(await ctrl.setEnabled(true), isTrue);
    expect(c.read(phoneEventsProvider).on(now).single.title, 'Maths class');
    expect(prefs.getBool('planner.phoneCalendar'), isTrue);

    await ctrl.setEnabled(false);
    expect(c.read(phoneEventsProvider).events, isEmpty);
    await ctrl.refresh();
    expect(c.read(phoneEventsProvider).events, isEmpty, reason: 'off');
  });
}
