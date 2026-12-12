import 'package:aurix/core/planner/phone_calendar.dart';

/// A pretend phone calendar.
class FakePhoneCalendar implements PhoneCalendar {
  FakePhoneCalendar([this.items = const [], this.allowed = true]);

  List<CalendarEvent> items;
  bool allowed;
  int asks = 0;
  int reads = 0;

  @override
  Future<bool> hasPermission() async => allowed;

  @override
  Future<bool> requestPermission() async {
    asks++;
    return allowed;
  }

  @override
  Future<List<CalendarEvent>> events(DateTime from, DateTime to) async {
    reads++;
    return [
      for (final e in items)
        if (e.end.isAfter(from) && e.start.isBefore(to)) e,
    ];
  }
}
