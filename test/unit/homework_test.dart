import 'package:aurix/core/planner/planner.dart';
import 'package:aurix/core/study/homework.dart';
import 'package:aurix/core/study/timetable.dart';
import 'package:flutter_test/flutter_test.dart';

// Monday 14 December 2026, 6 PM.
final now = DateTime(2026, 12, 14, 18);
const table = [
  ClassSlot(id: '1', weekday: 1, start: 480, end: 520, subject: 'Maths'),
  ClassSlot(id: '2', weekday: 3, start: 480, end: 520, subject: 'Maths'),
  ClassSlot(id: '3', weekday: 2, start: 520, end: 560, subject: 'English'),
];
const subjects = ['Maths', 'English', 'Computer Applications'];

HomeworkRequest? _p(String m) => parseHomework(m, subjects, table, now);

void main() {
  test('Homework is due at the subject\'s next class after today', () {
    final hw = _p('maths homework ex 5.2')!;
    expect(hw.subject, 'Maths');
    expect(hw.what, 'ex 5.2');
    expect(hw.title, 'Maths homework: ex 5.2');
    expect(hw.due, DateTime(2026, 12, 16), reason: 'Wednesday Maths');
    expect(hw.fromTimetable, isTrue);
    expect(_p('English ka homework essay on trees')!.due,
        DateTime(2026, 12, 15));
  });

  test('A day in the message wins; unknown subjects still work', () {
    expect(_p('hw english essay for friday')!.due, DateTime(2026, 12, 18));
    final kal = _p('science homework kal tak page 40')!;
    expect(kal.subject, 'Science');
    expect(kal.due, DateTime(2026, 12, 15));
    expect(kal.fromTimetable, isFalse);
    expect(kal.what, 'page 40');
    final plain = _p('homework: write 2 pages')!;
    expect((plain.subject, plain.title), ('', 'Homework: write 2 pages'));
    expect(_p('computer applications homework program 7')!.subject,
        'Computer Applications');
  });

  test('Questions and reminders are not new homework', () {
    expect(_p('pending homework?'), isNull);
    expect(_p('homework kya hai'), isNull);
    expect(_p('remind me to do maths homework at 5 pm'), isNull);
    expect(_p('what is the capital of France'), isNull);
    expect(isHomeworkQuestion('koi homework baaki hai?'), isTrue);
    expect(isHomeworkQuestion('show my homework'), isTrue);
  });

  test('Open homework: only homework, not done, soonest first', () {
    PlanItem item(String id, String notes, DateTime? due, {bool done = false}) =>
        PlanItem(
          id: id,
          title: id,
          createdAt: now,
          notes: notes,
          due: due,
          done: done,
        );
    final list = openHomework([
      item('later', homeworkNotes('Maths'), DateTime(2026, 12, 18)),
      item('soon', homeworkNotes('English'), DateTime(2026, 12, 15)),
      item('done', homeworkNotes('Maths'), DateTime(2026, 12, 15), done: true),
      item('other', 'Revision plan', DateTime(2026, 12, 15)),
      item('undated', homeworkNotes(''), null),
    ]);
    expect(list.map((i) => i.id), ['soon', 'later', 'undated']);
    expect(homeworkSubject(list.first), 'English');
    expect(homeworkSubject(list.last), '');
  });

  test('With no class in the timetable it is due tomorrow', () {
    final (day, fromTable) = homeworkDue('Hindi', table, now);
    expect((day, fromTable), (DateTime(2026, 12, 15), false));
  });
}
