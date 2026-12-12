import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings/settings_controller.dart';
import 'planner.dart' show plannerClockProvider;

/// An event from the phone's own calendar (Google Calendar, Samsung,
/// iCloud…). Read only: AURIX never changes the phone calendar.
@immutable
class CalendarEvent {
  const CalendarEvent({
    required this.title,
    required this.start,
    required this.end,
    this.allDay = false,
    this.calendar = '',
  });

  final String title;
  final DateTime start;
  final DateTime end;
  final bool allDay;
  final String calendar;

  /// True when the event touches [day] (all-day events included).
  bool on(DateTime day) {
    final d0 = DateTime(day.year, day.month, day.day);
    if (allDay) {
      final s = _date(start);
      var e = _date(end);
      if (!e.isAfter(s)) e = s.add(const Duration(days: 1));
      return !d0.isBefore(s) && d0.isBefore(e);
    }
    final d1 = d0.add(const Duration(days: 1));
    if (start == end) return !start.isBefore(d0) && start.isBefore(d1);
    return start.isBefore(d1) && end.isAfter(d0);
  }

  /// The calendar day of an all-day time. Android keeps them at midnight
  /// UTC, iPhone at local midnight.
  static DateTime _date(DateTime t) {
    if (t.hour == 0 && t.minute == 0) return DateTime(t.year, t.month, t.day);
    final u = t.toUtc();
    return DateTime(u.year, u.month, u.day);
  }

  static CalendarEvent? fromMap(Object? m) {
    if (m is! Map) return null;
    final s = m['start'], e = m['end'];
    if (s is! int || e is! int) return null;
    final title = (m['title'] as String? ?? '').trim();
    return CalendarEvent(
      title: title.isEmpty ? '(No title)' : title,
      start: DateTime.fromMillisecondsSinceEpoch(s),
      end: DateTime.fromMillisecondsSinceEpoch(e),
      allDay: m['allDay'] == true,
      calendar: m['calendar'] as String? ?? '',
    );
  }
}

abstract interface class PhoneCalendar {
  Future<bool> hasPermission();
  Future<bool> requestPermission();
  Future<List<CalendarEvent>> events(DateTime from, DateTime to);
}

class ChannelPhoneCalendar implements PhoneCalendar {
  static const _channel = MethodChannel('aurix/calendar');

  @override
  Future<bool> hasPermission() async {
    try {
      return await _channel.invokeMethod<bool>('hasPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> requestPermission() async {
    try {
      return await _channel.invokeMethod<bool>('requestPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<List<CalendarEvent>> events(DateTime from, DateTime to) async {
    try {
      final raw = await _channel.invokeMethod<List<Object?>>('events', {
        'from': from.millisecondsSinceEpoch,
        'to': to.millisecondsSinceEpoch,
      });
      return (raw ?? const [])
          .map(CalendarEvent.fromMap)
          .whereType<CalendarEvent>()
          .toList()
        ..sort((a, b) => a.start.compareTo(b.start));
    } catch (_) {
      return const [];
    }
  }
}

final phoneCalendarProvider =
    Provider<PhoneCalendar>((ref) => ChannelPhoneCalendar());

@immutable
class PhoneEventsState {
  const PhoneEventsState({this.enabled = false, this.events = const []});

  final bool enabled;
  final List<CalendarEvent> events;

  List<CalendarEvent> on(DateTime day) =>
      [for (final e in events) if (e.on(day)) e];
}

final phoneEventsProvider =
    NotifierProvider<PhoneEventsController, PhoneEventsState>(
        PhoneEventsController.new);

/// The next 6 weeks of phone calendar events, when the user turns it on.
class PhoneEventsController extends Notifier<PhoneEventsState> {
  static const _key = 'planner.phoneCalendar';

  @override
  PhoneEventsState build() {
    final on =
        ref.watch(sharedPreferencesProvider).getBool(_key) ?? false;
    if (on) Future.microtask(refresh);
    return PhoneEventsState(enabled: on);
  }

  /// Turns it on (asking the phone for permission) or off. Returns false
  /// when the phone said no.
  Future<bool> setEnabled(bool on) async {
    final prefs = ref.read(sharedPreferencesProvider);
    if (!on) {
      await prefs.setBool(_key, false);
      state = const PhoneEventsState();
      return true;
    }
    if (!await ref.read(phoneCalendarProvider).requestPermission()) {
      return false;
    }
    await prefs.setBool(_key, true);
    state = const PhoneEventsState(enabled: true);
    await refresh();
    return true;
  }

  Future<void> refresh() async {
    if (!state.enabled) return;
    final now = ref.read(plannerClockProvider)();
    final from = DateTime(now.year, now.month, now.day)
        .subtract(const Duration(days: 7));
    final events = await ref
        .read(phoneCalendarProvider)
        .events(from, from.add(const Duration(days: 49)));
    if (ref.mounted && state.enabled) {
      state = PhoneEventsState(enabled: true, events: events);
    }
  }
}

/// "10:00 to 11:30 AM" or "All day".
String eventTime(CalendarEvent e) {
  if (e.allDay) return 'All day';
  String t(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
  }
  return '${t(e.start)} to ${t(e.end)}';
}
