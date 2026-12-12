import 'package:aurix/core/study/timetable.dart';
import 'package:flutter_test/flutter_test.dart';

// Monday 14 December 2026, 9:00 AM.
final monday9 = DateTime(2026, 12, 14, 9);

ClassSlot _c(String s, int day, String from, String to) => ClassSlot(
      id: '$s$day$from',
      weekday: day,
      start: parseClock(from)!,
      end: parseClock(to)!,
      subject: s,
    );

final week = [
  _c('Maths', 1, '8:00', '8:40'),
  _c('English', 1, '8:40', '9:20'),
  _c('Computer', 1, '9:20', '10:00'),
  _c('Hindi', 2, '8:00', '8:40'),
];

void main() {
  test('Clock times in many forms', () {
    expect(parseClock('9:40'), 9 * 60 + 40);
    expect(parseClock('09.40'), 9 * 60 + 40);
    expect(parseClock('2:30 pm'), 14 * 60 + 30);
    expect(parseClock('12 am'), 0);
    expect(parseClock('12:15 PM'), 12 * 60 + 15);
    expect(parseClock('14'), 14 * 60);
    expect(parseClock('25:00'), isNull);
    expect(parseClock('9:75'), isNull);
    expect(parseClock('13 pm'), isNull);
    expect(parseClock('soon'), isNull);
    expect(clockText(9 * 60 + 5), '9:05 AM');
    expect(clockText(12 * 60), '12:00 PM');
    expect(clockText(0), '12:00 AM');
  });

  test('Now, next, and the next school day', () {
    expect(currentClass(week, monday9)?.subject, 'English');
    expect(nextClass(week, monday9)!.$1.subject, 'Computer');
    final evening = DateTime(2026, 12, 14, 18);
    expect(currentClass(week, evening), isNull);
    final (c, day) = nextClass(week, evening)!;
    expect((c.subject, day), ('Hindi', DateTime(2026, 12, 15)));
    expect(classDayText(day, evening), 'tomorrow');
    // After Tuesday's class the next one is the coming Monday.
    final (c2, day2) = nextClass(week, DateTime(2026, 12, 15, 12))!;
    expect((c2.subject, classDayText(day2, DateTime(2026, 12, 15))),
        ('Maths', 'on Monday'));
    expect(nextClass(const [], monday9), isNull);
    expect(classesOn(week, 1).map((c) => c.subject),
        ['Maths', 'English', 'Computer']);
  });

  test('Overlapping classes are found', () {
    final a = _c('Art', 1, '8:30', '9:00');
    expect(clashes(a, week[0]), isTrue);
    expect(clashes(week[0], week[1]), isFalse, reason: 'back to back');
    expect(clashes(a, week[3]), isFalse, reason: 'another day');
  });

  test('Saved classes read back; bad ones are skipped', () {
    final c = ClassSlot.fromJson(week[2].toJson())!;
    expect((c.subject, c.weekday, c.start, c.end),
        ('Computer', 1, 560, 600));
    expect(
        ClassSlot.fromJson(
            {'id': 'x', 'weekday': 8, 'start': 1, 'end': 2, 'subject': 'A'}),
        isNull);
    expect(
        ClassSlot.fromJson(
            {'id': 'x', 'weekday': 1, 'start': 50, 'end': 40, 'subject': 'A'}),
        isNull);
    expect(ClassSlot.fromJson('x'), isNull);
  });

  test('Timetable questions and the day they ask about', () {
    expect(timetableQuestionDay('kal ka timetable', monday9), 2);
    expect(timetableQuestionDay('what classes do I have today', monday9), 1);
    expect(timetableQuestionDay('friday ko kaunsi class hai', monday9), 5);
    expect(timetableQuestionDay('shukravar ki classes', monday9), 5);
    expect(timetableQuestionDay('my time table', monday9), 1);
    expect(timetableQuestionDay('what is a class in java', monday9), isNull);
    expect(timetableQuestionDay('remind me to call mom', monday9), isNull);
    expect(asksNextClass('next class kaunsi hai'), isTrue);
    expect(asksNextClass('abhi kaunsa period hai'), isTrue);
    expect(asksNextClass('kal ka timetable'), isFalse);
  });
}
