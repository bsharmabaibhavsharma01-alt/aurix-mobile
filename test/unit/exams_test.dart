import 'package:aurix/core/study/exams.dart';
import 'package:flutter_test/flutter_test.dart';

final today = DateTime(2026, 12, 28, 9);

Exam _e(String s, int day, [int month = 1, int year = 2027]) =>
    Exam(id: s, subject: s, date: DateTime(year, month, day));

void main() {
  test('Countdown words and upcoming order', () {
    final exams = [_e('Hindi', 6), _e('English', 4), _e('Old', 20, 12, 2026)];
    expect(upcomingExams(exams, today).map((e) => e.subject),
        ['English', 'Hindi']);
    expect(whenExam(_e('A', 28, 12, 2026), today), 'today');
    expect(whenExam(_e('A', 29, 12, 2026), today), 'tomorrow');
    expect(whenExam(_e('English', 4), today), 'in 7 days');
  });

  test('Revision plan: the day before is for that paper, exam days free', () {
    final plan = revisionPlan(
      [_e('English', 4), _e('Hindi', 6), _e('Maths', 8)],
      today,
    );
    String on(int m, int d) => [
          for (final p in plan)
            if (p.$1 == DateTime(m == 12 ? 2026 : 2027, m, d)) p.$2,
        ].join(', ');
    expect(on(1, 3), 'English');
    expect(on(1, 4), '', reason: 'exam day');
    expect(on(1, 5), 'Hindi');
    expect(on(1, 7), 'Maths');
    expect(on(1, 8), '', reason: 'nothing after the last exam');
    // Earlier days take two subjects and take turns.
    expect(on(12, 28).split(', '), hasLength(2));
    final early = {for (final p in plan) if (p.$1.month == 12) p.$2};
    expect(early, containsAll(['English', 'Hindi', 'Maths']));
    expect(revisionPlan(const [], today), isEmpty);
  });

  test('Saved exams read back; bad ones are skipped', () {
    final e = Exam.fromJson(_e('Geography', 9).toJson())!;
    expect((e.subject, e.day), ('Geography', DateTime(2027, 1, 9)));
    expect(Exam.fromJson({'subject': 'x'}), isNull);
    expect(Exam.fromJson(3), isNull);
  });

  test('Exam questions in English and Hinglish', () {
    expect(isExamQuestion('next exam kab hai?'), isTrue);
    expect(isExamQuestion('When is my next exam'), isTrue);
    expect(isExamQuestion('agla paper kab hai'), isTrue);
    expect(isExamQuestion('exam tips for maths'), isFalse);
    expect(isExamQuestion('when is the movie'), isFalse);
  });

  test('Exams said in chat are found with their date', () {
    final t = DateTime(2026, 12, 14, 18);
    expect(parseExamAdd('English exam on 4 January', const [], t),
        ('English', DateTime(2027, 1, 4)));
    expect(parseExamAdd('maths ka paper 10 jan ko hai', const [], t),
        ('Maths', DateTime(2027, 1, 10)));
    expect(parseExamAdd('hindi exam 20/12', const [], t),
        ('Hindi', DateTime(2026, 12, 20)));
    expect(parseExamAdd('Computer Applications test kal hai',
            const ['Computer Applications'], t),
        ('Computer Applications', DateTime(2026, 12, 15)));
    expect(parseExamAdd('geography exam December 18th', const [], t),
        ('Geography', DateTime(2026, 12, 18)));
    expect(parseExamAdd('My exam starts on 4 January', const [], t), isNull,
        reason: 'no subject, so it stays a memory');
    expect(parseExamAdd('next exam kab hai?', const [], t), isNull);
    expect(parseExamAdd('english exam 31 feb', const [], t), isNull);
    expect(parseExamAdd('when is the maths exam on 4 jan?', const [], t),
        isNull);
  });
}
