import 'package:flutter/material.dart';

/// Part of the day, used for the Home greeting.
enum DayPart { morning, afternoon, evening, night }

DayPart dayPartOf(DateTime time) {
  final hour = time.hour;
  if (hour >= 5 && hour < 12) return DayPart.morning;
  if (hour >= 12 && hour < 17) return DayPart.afternoon;
  if (hour >= 17 && hour < 21) return DayPart.evening;
  return DayPart.night;
}

String greetingFor(DateTime time) {
  switch (dayPartOf(time)) {
    case DayPart.morning:
      return 'Good morning';
    case DayPart.afternoon:
      return 'Good afternoon';
    case DayPart.evening:
      return 'Good evening';
    case DayPart.night:
      return 'Good night';
  }
}

IconData greetingIconFor(DateTime time) {
  switch (dayPartOf(time)) {
    case DayPart.morning:
      return Icons.wb_sunny_outlined;
    case DayPart.afternoon:
      return Icons.light_mode_outlined;
    case DayPart.evening:
      return Icons.nights_stay_outlined;
    case DayPart.night:
      return Icons.dark_mode_outlined;
  }
}

const List<String> _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

const List<String> _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// "Friday, 11 December"
String formatLongDate(DateTime time) =>
    '${_weekdays[time.weekday - 1]}, ${time.day} ${_months[time.month - 1]}';

/// "9:05 AM", "11:30 PM"
String formatTime(DateTime time) {
  final hour12 = time.hour % 12 == 0 ? 12 : time.hour % 12;
  final minute = time.minute.toString().padLeft(2, '0');
  final suffix = time.hour < 12 ? 'AM' : 'PM';
  return '$hour12:$minute $suffix';
}
