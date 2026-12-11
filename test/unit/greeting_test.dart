import 'package:aurix/features/home/greeting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Greeting follows the time of day', () {
    expect(greetingFor(DateTime(2026, 12, 11, 6)), 'Good morning');
    expect(greetingFor(DateTime(2026, 12, 11, 11, 59)), 'Good morning');
    expect(greetingFor(DateTime(2026, 12, 11, 12)), 'Good afternoon');
    expect(greetingFor(DateTime(2026, 12, 11, 18)), 'Good evening');
    expect(greetingFor(DateTime(2026, 12, 11, 23)), 'Good night');
    expect(greetingFor(DateTime(2026, 12, 11, 3)), 'Good night');
  });

  test('Dates and times read naturally', () {
    expect(formatLongDate(DateTime(2026, 12, 11)), 'Friday, 11 December');
    expect(formatLongDate(DateTime(2027, 1, 4)), 'Monday, 4 January');
    expect(formatTime(DateTime(2026, 12, 11, 0, 7)), '12:07 AM');
    expect(formatTime(DateTime(2026, 12, 11, 9, 5)), '9:05 AM');
    expect(formatTime(DateTime(2026, 12, 11, 12, 30)), '12:30 PM');
    expect(formatTime(DateTime(2026, 12, 11, 23, 45)), '11:45 PM');
  });
}
