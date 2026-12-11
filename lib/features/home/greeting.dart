import 'package:flutter/material.dart';

import '../../core/settings/app_language.dart';

/// Part of the day, used for the Home greeting.
enum DayPart { morning, afternoon, evening, night }

DayPart dayPartOf(DateTime time) {
  final hour = time.hour;
  if (hour >= 5 && hour < 12) return DayPart.morning;
  if (hour >= 12 && hour < 17) return DayPart.afternoon;
  if (hour >= 17 && hour < 21) return DayPart.evening;
  return DayPart.night;
}

const Map<AppLanguage, Map<DayPart, String>> _greetings = {
  AppLanguage.english: {
    DayPart.morning: 'Good morning',
    DayPart.afternoon: 'Good afternoon',
    DayPart.evening: 'Good evening',
    DayPart.night: 'Good night',
  },
  AppLanguage.hindi: {
    DayPart.morning: 'सुप्रभात',
    DayPart.afternoon: 'नमस्ते',
    DayPart.evening: 'शुभ संध्या',
    DayPart.night: 'शुभ रात्रि',
  },
  AppLanguage.hinglish: {
    DayPart.morning: 'Suprabhat',
    DayPart.afternoon: 'Namaste',
    DayPart.evening: 'Shubh sandhya',
    DayPart.night: 'Shubh ratri',
  },
};

/// "Good morning", or "Good morning, Baibhav" when a name is given.
String greetingFor(
  DateTime time, {
  AppLanguage language = AppLanguage.english,
  String name = '',
}) {
  final base = _greetings[language]![dayPartOf(time)]!;
  final clean = name.trim();
  return clean.isEmpty ? base : '$base, $clean';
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

const List<String> _weekdaysHindi = [
  'सोमवार',
  'मंगलवार',
  'बुधवार',
  'गुरुवार',
  'शुक्रवार',
  'शनिवार',
  'रविवार',
];

const List<String> _monthsHindi = [
  'जनवरी',
  'फ़रवरी',
  'मार्च',
  'अप्रैल',
  'मई',
  'जून',
  'जुलाई',
  'अगस्त',
  'सितंबर',
  'अक्टूबर',
  'नवंबर',
  'दिसंबर',
];

/// "Friday, 11 December" (Hindi: "शुक्रवार, 11 दिसंबर").
String formatLongDate(
  DateTime time, {
  AppLanguage language = AppLanguage.english,
}) {
  final hindi = language == AppLanguage.hindi;
  final weekday = (hindi ? _weekdaysHindi : _weekdays)[time.weekday - 1];
  final month = (hindi ? _monthsHindi : _months)[time.month - 1];
  return '$weekday, ${time.day} $month';
}

/// "9:05 AM", "11:30 PM"
String formatTime(DateTime time) {
  final hour12 = time.hour % 12 == 0 ? 12 : time.hour % 12;
  final minute = time.minute.toString().padLeft(2, '0');
  final suffix = time.hour < 12 ? 'AM' : 'PM';
  return '$hour12:$minute $suffix';
}
