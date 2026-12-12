import 'package:aurix/core/planner/reminders.dart';
import 'package:aurix/core/settings/settings_controller.dart';
import 'package:aurix/core/study/exams.dart';
import 'package:aurix/core/study/flashcards.dart';
import 'package:aurix/core/study/focus_timer.dart';
import 'package:aurix/core/study/subject_time.dart';
import 'package:aurix/core/study/timetable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_reminders.dart';

final now = DateTime(2026, 12, 14, 18);

void main() {
  test('Minutes add up per subject and per week, most first', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await addSubjectMinutes(prefs, now, 'Maths', 25);
    await addSubjectMinutes(prefs, now, 'Maths', 25);
    await addSubjectMinutes(prefs, now, 'Hindi', 15);
    await addSubjectMinutes(prefs, DateTime(2026, 12, 12), 'Hindi', 45);
    expect(subjectMinutesOn(prefs, now), {'Maths': 50, 'Hindi': 15});
    expect(subjectMinutes(prefs, [now]), [('Maths', 50), ('Hindi', 15)]);
    final week = [for (var i = 6; i >= 0; i--) DateTime(2026, 12, 14 - i)];
    expect(subjectMinutes(prefs, week), [('Hindi', 60), ('Maths', 50)]);
    await prefs.setString('study.subjects.2026-12-13', 'not json');
    expect(subjectMinutesOn(prefs, DateTime(2026, 12, 13)), isEmpty);
  });

  test('Subjects to pick: coming exams first, then the timetable, once',
      () {
    final exams = [
      Exam(id: 'a', subject: 'English', date: DateTime(2027, 1, 4)),
      Exam(id: 'b', subject: 'Old', date: DateTime(2026, 11, 1)),
    ];
    const table = [
      ClassSlot(id: '1', weekday: 1, start: 480, end: 520, subject: 'Maths'),
      ClassSlot(id: '2', weekday: 2, start: 480, end: 520, subject: 'english'),
      ClassSlot(id: '3', weekday: 3, start: 480, end: 520, subject: 'Maths'),
    ];
    expect(studySubjects(exams, table, now), ['English', 'Maths']);
  });

  test('Exams coming soon with no focus time are picked out', () {
    final exams = [
      Exam(id: 'a', subject: 'English', date: DateTime(2026, 12, 20)),
      Exam(id: 'b', subject: 'Hindi', date: DateTime(2026, 12, 22)),
      Exam(id: 'c', subject: 'Maths', date: DateTime(2027, 2, 1)),
    ];
    final soon = neglectedExams(exams, [('english', 30)], now);
    expect(soon.map((e) => e.subject), ['Hindi'],
        reason: 'English was studied, Maths is far away');
  });

  test('Study time questions', () {
    expect(asksStudyTime('kitna padha is hafte?'), isTrue);
    expect(asksStudyTime('How much did I study this week'), isTrue);
    expect(asksStudyTime('show my study time'), isTrue);
    expect(asksStudyTime('how much is 5 times 6'), isFalse);
  });

  test('A focus session counts for its subject', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    var clock = now;
    final c = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      studyClockProvider.overrideWithValue(() => clock),
      reminderSchedulerProvider.overrideWithValue(FakeReminderScheduler()),
    ]);
    addTearDown(c.dispose);
    final timer = c.read(focusTimerProvider.notifier);
    await timer.setSubject('Geography');
    await timer.setLengths(focus: 15);
    await timer.start();
    clock = now.add(const Duration(minutes: 15));
    timer.tick();
    await Future<void>.delayed(Duration.zero);
    expect(subjectMinutesOn(prefs, now), {'Geography': 15});
    expect(prefs.getString('study.focusSubject'), 'Geography');
    await timer.setSubject(null);
    expect(c.read(focusTimerProvider).subject, isNull);
    await timer.skip(); // rest → focus, nothing counted
    await timer.start();
    clock = clock.add(const Duration(minutes: 15));
    timer.tick();
    expect(subjectMinutesOn(prefs, now), {'Geography': 15},
        reason: 'no subject picked this time');
    expect(c.read(focusTimerProvider).minutesToday, 30);
  });
}
