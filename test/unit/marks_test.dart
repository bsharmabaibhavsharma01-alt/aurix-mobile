import 'package:aurix/core/study/marks.dart';
import 'package:flutter_test/flutter_test.dart';

TestMark _m(String s, double got, double out, int day) => TestMark(
    id: '$s$day', subject: s, got: got, outOf: out, date: DateTime(2026, 12, day));

void main() {
  test('Averages per subject, overall, and the latest trend', () {
    final all = [
      _m('Maths', 40, 50, 1), // 80%
      _m('Maths', 45, 50, 8), // 90%
      _m('English', 18, 20, 3), // 90%
      _m('english', 35, 50, 9), // 70%
    ];
    final subs = subjectAverages(all);
    expect(subs.map((s) => s.$1), ['Maths', 'English']);
    expect(subs.first.$2, closeTo(85, 0.01));
    expect(subs.last.$2, closeTo(53 * 100 / 70, 0.01));
    expect(subs.last.$3, 2);
    expect(overallPercent(all), closeTo((85 + 53 * 100 / 70) / 2, 0.01));
    expect(overallPercent(const []), isNull);
    expect(subjectTrend(all, 'maths'), closeTo(10, 0.01));
    expect(subjectTrend(all, 'English'), closeTo(-20, 0.01));
    expect(subjectTrend(all, 'Hindi'), isNull);
  });

  test('Numbers read well', () {
    expect(marksNumber(42), '42');
    expect(marksNumber(42.5), '42.5');
    expect(percentText(87.456), '87.5%');
  });

  test('Saved marks read back; bad ones are skipped', () {
    final m = TestMark.fromJson(_m('Hindi', 30, 40, 5).toJson())!;
    expect((m.subject, m.got, m.outOf, m.percent), ('Hindi', 30, 40, 75));
    expect(
        TestMark.fromJson({
          'id': 'x',
          'subject': 'A',
          'got': 60,
          'outOf': 50,
          'date': '2026-12-01'
        }),
        isNull);
    expect(TestMark.fromJson('x'), isNull);
  });

  test('Results said in chat', () {
    expect(parseMarks('maths mein 42/50 aaye', const []), ('Maths', 42, 50));
    expect(parseMarks('got 18 out of 20 in English', const []),
        ('English', 18, 20));
    expect(parseMarks('Computer Applications test 92/100', const ['Computer Applications']),
        ('Computer Applications', 92, 100));
    expect(parseMarks('science test 35.5/40', const []), ('Science', 35.5, 40));
    expect(parseMarks('maths 60/50 marks', const []), isNull);
    expect(parseMarks('3/4 cup of milk in the recipe', const []), isNull);
    expect(parseMarks('spent 200 on books', const []), isNull);
    expect(asksMarks('mera average kya hai'), isTrue);
    expect(asksMarks('how are my marks'), isTrue);
    expect(asksMarks('make a timetable'), isFalse);
  });
}
