import 'package:aurix/core/planner/planner.dart';
import 'package:aurix/core/planner/reminders.dart';
import 'package:aurix/core/planner/when_parser.dart';
import 'package:flutter_test/flutter_test.dart';

// Friday 11 December 2026, 10:00.
final now = DateTime(2026, 12, 11, 10);

PlanRequest p(String text) => parsePlanRequest(text, now)!;

void main() {
  test('English reminders', () {
    var r = p('Remind me to call Ma at 5 pm');
    expect(r.kind, PlanKind.reminder);
    expect(r.title, 'Call Ma');
    expect(r.due, DateTime(2026, 12, 11, 17));

    r = p('remind me tomorrow at 7:30 am to revise chemistry');
    expect(r.title, 'Revise chemistry');
    expect(r.due, DateTime(2026, 12, 12, 7, 30));

    r = p('Remind me in 10 minutes to take the milk off');
    expect(r.due, DateTime(2026, 12, 11, 10, 10));
    expect(r.title, 'Take the milk off');

    r = p('remind me about the maths test on 4 January');
    expect(r.title, 'The maths test');
    expect(r.due, DateTime(2027, 1, 4, 9));
  });

  test('Hinglish and Hindi reminders', () {
    var r = p('kal subah 6 baje gym jana yaad dilana');
    expect(r.kind, PlanKind.reminder);
    expect(r.title, 'Gym jana');
    expect(r.due, DateTime(2026, 12, 12, 6));

    r = p('shaam saade 7 baje Rohan ko call karna yaad dila dena');
    expect(r.title, 'Rohan ko call karna');
    expect(r.due, DateTime(2026, 12, 11, 19, 30));

    r = p('30 minute baad chai yaad dilana');
    expect(r.due, DateTime(2026, 12, 11, 10, 30));
    expect(r.title, 'Chai');

    r = p('कल 5 बजे दवाई याद दिलाना');
    expect(r.due, DateTime(2026, 12, 12, 17));
    expect(r.title, 'दवाई');
  });

  test('Alarms', () {
    var r = p('Set an alarm for 6 am tomorrow');
    expect(r.kind, PlanKind.alarm);
    expect(r.title, 'Alarm');
    expect(r.due, DateTime(2026, 12, 12, 6));

    r = p('subah 5:30 ka alarm lagao');
    expect(r.kind, PlanKind.alarm);
    // 5:30 this morning has passed, so tomorrow.
    expect(r.due, DateTime(2026, 12, 12, 5, 30));

    r = p('wake me up at 6 every day');
    expect(r.repeat, RepeatRule.daily);
    expect(r.due, DateTime(2026, 12, 12, 6));
    expect(parsePlanRequest('set an alarm', now), isNull);
  });

  test('Tasks', () {
    var r = p('add task buy geometry box');
    expect(r.kind, PlanKind.task);
    expect(r.title, 'Buy geometry box');
    expect(r.due, isNull);

    r = p('add submit project to my list');
    expect(r.title, 'Submit project');

    r = p('add task physics revision tomorrow');
    expect(r.due, DateTime(2026, 12, 12));
    expect(r.hasTime, isFalse);

    r = p('notebook kharidna task mein add karo');
    expect(r.title, 'Notebook kharidna');
  });

  test('Days, weekdays and repeats', () {
    var r = p('remind me to water plants every monday at 8 am');
    expect(r.repeat, RepeatRule.weekly);
    expect(r.due, DateTime(2026, 12, 14, 8));

    r = p('remind me to drink water daily at 11');
    expect(r.repeat, RepeatRule.daily);
    expect(r.due, DateTime(2026, 12, 11, 11));

    r = p('remind me on Sunday to call Nani');
    expect(r.due, DateTime(2026, 12, 13, 9));
    expect(r.title, 'Call Nani');

    r = p('remind me at 9 to sleep');
    // 9 this morning has passed, so 9 at night.
    expect(r.due, DateTime(2026, 12, 11, 21));
  });

  test('Ordinary messages are not plans', () {
    for (final text in [
      'Explain photosynthesis',
      'How do alarms work?',
      'What should I do tomorrow?',
      'I have a task for you',
      'remind me',
    ]) {
      expect(parsePlanRequest(text, now), isNull, reason: text);
    }
  });

  test('Repeats find the next ring', () {
    final at = DateTime(2026, 12, 10, 7);
    expect(
      nextOccurrence(at, RepeatRule.daily, now),
      DateTime(2026, 12, 12, 7),
    );
    expect(
      nextOccurrence(at, RepeatRule.weekdays, now),
      DateTime(2026, 12, 14, 7),
    );
    expect(
      nextOccurrence(at, RepeatRule.weekly, now),
      DateTime(2026, 12, 17, 7),
    );
  });
}
