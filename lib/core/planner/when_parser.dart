import 'planner.dart';
import 'reminders.dart';

/// A reminder, alarm or task read from a chat message.
class PlanRequest {
  const PlanRequest({
    required this.kind,
    required this.title,
    this.due,
    this.hasTime = false,
    this.repeat = RepeatRule.none,
  });

  final PlanKind kind;
  final String title;
  final DateTime? due;
  final bool hasTime;
  final RepeatRule repeat;
}

/// What a time phrase in a message means.
class WhenResult {
  const WhenResult(
      {this.day, this.hour, this.minute = 0, this.repeat, this.at});

  /// Date only (midnight), when a day was named.
  final DateTime? day;
  final int? hour;
  final int minute;
  final RepeatRule? repeat;

  /// Exact moment for "in 10 minutes".
  final DateTime? at;
}

final _reminderStart = RegExp(
  r'^(?:please\s+|pls\s+)?(?:remind\s+me|set\s+(?:a\s+)?reminder|reminder)\b(?:\s+(?:to|about|that|for)\b)?\s*',
  caseSensitive: false,
);
final _reminderEnd = RegExp(
  r'\s*(?:ye\s+|yeh\s+|mujhe\s+)?(?:yaad\s+dila(?:na|o|dena|\s+dena|iye)|remind\s+kar(?:na|o|\s+dena|\s+do)|reminder\s+(?:laga|set\s+kar)(?:o|na|\s+do|\s+dena))[\s.!]*$',
  caseSensitive: false,
);
final _reminderEndHindi =
    RegExp(r'\s*(?:मुझे\s+)?याद\s+दिला(?:ना|ओ|\s+देना|इए)[\s।.!]*$');

final _alarmStart = RegExp(
  r'^(?:please\s+)?(?:set\s+(?:an?\s+)?alarm|wake\s+me(?:\s+up)?|alarm)\b(?:\s+for\b)?\s*',
  caseSensitive: false,
);
final _alarmEnd = RegExp(
  r'\s*(?:ka\s+|ki\s+)?alarm\s+(?:laga|set\s+kar|lga)(?:o|na|\s+do|\s+dena|iye)?[\s.!]*$|\s*(?:mujhe\s+)?utha\s+(?:dena|do|na)[\s.!]*$',
  caseSensitive: false,
);
final _alarmEndHindi =
    RegExp(r'\s*(?:का\s+)?अलार्म\s+लगा(?:ओ|ना|\s+दो|इए)[\s।.!]*$');

final _taskStart = RegExp(
  r'^(?:please\s+)?(?:add\s+(?:a\s+)?(?:task|to-?do)|new\s+task|to-?do|task)\s*[:,-]?\s+',
  caseSensitive: false,
);
final _taskListEnd = RegExp(
  r'^(?:please\s+)?add\s+(.+?)\s+to\s+(?:my\s+)?(?:tasks|task\s+list|to-?do\s+list|list|planner)[\s.!]*$',
  caseSensitive: false,
);
final _taskEndHinglish = RegExp(
  r'\s*(?:ko\s+)?(?:task|to-?do)\s+(?:mein\s+|me\s+)?(?:add|daal|dal|likh)\s*(?:karo|kar\s+do|do|dena|o)?[\s.!]*$',
  caseSensitive: false,
);

/// Reads "remind me to call Ma at 5 pm", "kal subah 6 baje ka alarm
/// lagao", "add task buy notebook tomorrow" and similar. Returns null for
/// anything else. [now] decides what "today" and "kal" mean.
PlanRequest? parsePlanRequest(String message, DateTime now) {
  var text = message.trim();
  if (text.isEmpty || text.length > 300) return null;
  if (text.endsWith('?')) return null;

  PlanKind? kind;
  final listMatch = _taskListEnd.firstMatch(text);
  if (listMatch != null) {
    kind = PlanKind.task;
    text = listMatch.group(1)!;
  } else {
    for (final (pattern, k, atStart) in [
      (_alarmStart, PlanKind.alarm, true),
      (_alarmEnd, PlanKind.alarm, false),
      (_alarmEndHindi, PlanKind.alarm, false),
      (_reminderStart, PlanKind.reminder, true),
      (_reminderEnd, PlanKind.reminder, false),
      (_reminderEndHindi, PlanKind.reminder, false),
      (_taskStart, PlanKind.task, true),
      (_taskEndHinglish, PlanKind.task, false),
    ]) {
      final m = pattern.firstMatch(text);
      if (m == null) continue;
      if (atStart && m.start != 0) continue;
      kind = k;
      text = '${text.substring(0, m.start)} ${text.substring(m.end)}'.trim();
      break;
    }
  }
  if (kind == null) return null;

  final found = findWhen(text, now, morningFirst: kind == PlanKind.alarm);
  var title = cleanTitle(found.$2);
  final when = found.$1;

  if (kind == PlanKind.alarm && title.isEmpty) title = 'Alarm';
  if (title.isEmpty) return null;

  DateTime? due;
  var hasTime = false;
  final repeat = when?.repeat ?? RepeatRule.none;
  if (when?.at != null) {
    due = when!.at;
    hasTime = true;
  } else if (when != null && (when.hour != null || when.day != null)) {
    final base = when.day ?? DateTime(now.year, now.month, now.day);
    if (when.hour != null) {
      var hour = when.hour!;
      final minute = when.minute;
      due = DateTime(base.year, base.month, base.day, hour, minute);
      hasTime = true;
      if (when.day == null && !due.isAfter(now)) {
        due = due.add(const Duration(days: 1));
      }
    } else if (kind == PlanKind.task) {
      due = base;
    } else {
      // A reminder on a day with no time rings at 9 in the morning.
      due = DateTime(base.year, base.month, base.day, 9);
      hasTime = true;
    }
  } else if (repeat != RepeatRule.none) {
    due = DateTime(now.year, now.month, now.day, 9);
    hasTime = true;
  }
  if (kind != PlanKind.task && !hasTime) {
    // A reminder or alarm needs a time; without one it is a plain task.
    kind = kind == PlanKind.alarm ? null : PlanKind.task;
    if (kind == null) return null;
  }
  return PlanRequest(
    kind: kind,
    title: title,
    due: due,
    hasTime: hasTime,
    repeat: repeat,
  );
}

const _months = {
  'jan': 1,
  'january': 1,
  'feb': 2,
  'february': 2,
  'mar': 3,
  'march': 3,
  'apr': 4,
  'april': 4,
  'may': 5,
  'jun': 6,
  'june': 6,
  'jul': 7,
  'july': 7,
  'aug': 8,
  'august': 8,
  'sep': 9,
  'sept': 9,
  'september': 9,
  'oct': 10,
  'october': 10,
  'nov': 11,
  'november': 11,
  'dec': 12,
  'december': 12,
};

const _weekdays = {
  'monday': 1,
  'mon': 1,
  'somvar': 1,
  'somwar': 1,
  'सोमवार': 1,
  'tuesday': 2,
  'tue': 2,
  'mangalvar': 2,
  'mangalwar': 2,
  'मंगलवार': 2,
  'wednesday': 3,
  'wed': 3,
  'budhvar': 3,
  'budhwar': 3,
  'बुधवार': 3,
  'thursday': 4,
  'thu': 4,
  'guruvar': 4,
  'guruwar': 4,
  'गुरुवार': 4,
  'friday': 5,
  'fri': 5,
  'shukravar': 5,
  'shukrawar': 5,
  'शुक्रवार': 5,
  'saturday': 6,
  'sat': 6,
  'shanivar': 6,
  'shaniwar': 6,
  'शनिवार': 6,
  'sunday': 7,
  'sun': 7,
  'ravivar': 7,
  'raviwar': 7,
  'itwar': 7,
  'रविवार': 7,
};

/// Finds the day, time and repeat in [text]. Returns what it found (or
/// null) and the text with those words taken out.
(WhenResult?, String) findWhen(
  String input,
  DateTime now, {
  bool morningFirst = false,
}) {
  var text = ' $input ';
  final today = DateTime(now.year, now.month, now.day);
  DateTime? day;
  int? hour;
  var minute = 0;
  RepeatRule? repeat;
  DateTime? at;
  String? period; // am, pm, morning, evening…

  String cut(Match m) {
    text = '${text.substring(0, m.start)} ${text.substring(m.end)}';
    return m.group(0)!;
  }

  RegExpMatch? first(String pattern) =>
      RegExp(pattern, caseSensitive: false).firstMatch(text);

  // In 10 minutes / 2 ghante baad.
  var m = first(r'\s(?:in|after)\s+(\d{1,3})\s*(min(?:ute)?s?|hours?|hrs?)\b');
  m ??= first(
      r'\s(\d{1,3})\s*(min(?:ute)?s?|minat|ghante|ghanta|hours?)\s+(?:baad|bad|mein|me)\b');
  if (m != null) {
    final n = int.parse(m.group(1)!);
    final unit = m.group(2)!.toLowerCase();
    final minutes = unit.startsWith('m') ? n : n * 60;
    at = now.add(Duration(minutes: minutes));
    cut(m);
  }

  // Repeats.
  m = first(r'\s(?:every\s*day|daily|roz(?:ana)?|har\s+(?:din|roz))\b');
  if (m != null) {
    repeat = RepeatRule.daily;
    cut(m);
  }
  m = first(r'\s(?:on\s+)?(?:weekdays|every\s+weekday|monday\s+to\s+friday)\b');
  if (m != null) {
    repeat = RepeatRule.weekdays;
    cut(m);
  }
  m = first(r'\s(?:every|har)\s+([a-zA-Zऀ-ॿ]+)\b');
  if (m != null && _weekdays.containsKey(m.group(1)!.toLowerCase())) {
    repeat = RepeatRule.weekly;
    day = _nextWeekday(today, _weekdays[m.group(1)!.toLowerCase()]!, now,
        allowToday: true);
    cut(m);
  }

  // Day words.
  m = first(r'\s(?:day\s+after\s+tomorrow|parso|parson|परसों)\s');
  if (m != null) {
    day = today.add(const Duration(days: 2));
    cut(m);
  }
  m = first(r'\s(?:tomorrow|tmrw|kal|कल)\s');
  if (m != null) {
    day = today.add(const Duration(days: 1));
    cut(m);
  }
  m = first(r'\s(?:today|aaj|tonight|आज)\s');
  if (m != null) {
    day = today;
    if (m.group(0)!.toLowerCase().contains('tonight')) period = 'pm';
    cut(m);
  }
  // 4 January / Jan 4 / 4th of jan.
  m = first(
      r'\s(?:on\s+)?(\d{1,2})(?:st|nd|rd|th)?\s+(?:of\s+)?([a-zA-Z]{3,9})\b');
  if (m != null && _months.containsKey(m.group(2)!.toLowerCase())) {
    day = _dateFor(
        int.parse(m.group(1)!), _months[m.group(2)!.toLowerCase()]!, today);
    cut(m);
  } else {
    m = first(r'\s(?:on\s+)?([a-zA-Z]{3,9})\s+(\d{1,2})(?:st|nd|rd|th)?\b');
    if (m != null && _months.containsKey(m.group(1)!.toLowerCase())) {
      day = _dateFor(
          int.parse(m.group(2)!), _months[m.group(1)!.toLowerCase()]!, today);
      cut(m);
    }
  }
  // Weekday names: "on Friday", "Friday ko".
  if (day == null) {
    for (final entry in _weekdays.entries) {
      if (entry.key.length <= 3) continue;
      m = first(
          '\\s(?:on\\s+|next\\s+)?${entry.key}(?:\\s+ko)?(?=[\\s.,!]|\$)');
      if (m != null) {
        day = _nextWeekday(today, entry.value, now);
        cut(m);
        break;
      }
    }
  }

  // Part of the day.
  m = first(r'\s(?:in\s+the\s+)?(morning|subah|सुबह)(?=[\s.,!]|$)');
  if (m != null) {
    period = 'morning';
    cut(m);
  }
  m = first(
      r'\s(?:in\s+the\s+)?(afternoon|dopahar|dopehar|दोपहर)(?=[\s.,!]|$)');
  if (m != null) {
    period = 'afternoon';
    cut(m);
  }
  m = first(r'\s(?:in\s+the\s+)?(evening|shaam|sham|शाम)(?=[\s.,!]|$)');
  if (m != null) {
    period = 'evening';
    cut(m);
  }
  m = first(r'\s(?:at\s+)?(night|raat|rat|रात)(?=[\s.,!]|$)');
  if (m != null) {
    period = 'night';
    cut(m);
  }

  // Clock time: "at 5:30 pm", "17:30", "5 baje", "saade 5 baje".
  m = first(
      r'\s(saade|sade|sawa|paune|साढ़े|सवा|पौने)\s+(\d{1,2})\s*(?:baje|बजे)?(?=[\s.,!]|$)');
  if (m != null) {
    final word = m.group(1)!.toLowerCase();
    var h = int.parse(m.group(2)!);
    if (word.startsWith('saa') || word.startsWith('sad') || word == 'साढ़े') {
      minute = 30;
    } else if (word.startsWith('saw') || word == 'सवा') {
      minute = 15;
    } else {
      h -= 1;
      minute = 45;
    }
    hour = h;
    cut(m);
  } else {
    m = first(
        r'\s(?:at\s+|@\s*)?(\d{1,2})(?:[:.](\d{2}))?\s*(am|pm|a\.m\.|p\.m\.|baje|बजे)(?=[\s.,!]|$)');
    m ??= first(r'\s(?:at\s+|@\s*)(\d{1,2})(?:[:.](\d{2}))?\b');
    m ??= first(r'\s(\d{1,2})[:.](\d{2})\b');
    if (m == null && morningFirst) m = first(r'^\s*(\d{1,2})(?=\s|$)');
    if (m != null) {
      hour = int.parse(m.group(1)!);
      minute = m.group(2) != null ? int.parse(m.group(2)!) : 0;
      final suffix = m.groupCount >= 3 ? m.group(3)?.toLowerCase() : null;
      if (suffix != null && suffix.startsWith('a')) period = 'am';
      if (suffix != null && suffix.startsWith('p')) period = 'pm';
      cut(m);
    }
  }
  if (hour != null && (hour > 23 || minute > 59)) {
    hour = null;
    minute = 0;
  }
  if (hour == null && period != null && at == null) {
    // "kal subah" with no hour: a sensible default.
    hour = switch (period) {
      'morning' => 8,
      'afternoon' => 14,
      'evening' => 18,
      'night' => 21,
      _ => null,
    };
  }
  if (hour != null && hour <= 12) {
    switch (period) {
      case 'pm' || 'evening' || 'night':
        if (hour < 12) hour += 12;
        if (period == 'night' && hour == 24) hour = 0;
      case 'afternoon':
        if (hour < 12 && hour != 0) hour += 12;
      case 'am' || 'morning':
        if (hour == 12) hour = 0;
      default:
        // No am or pm. Alarms are usually for the morning. Otherwise pick
        // the next time still ahead, and treat 1 to 6 as afternoon or
        // evening.
        if (morningFirst) {
          if (hour == 12) hour = 0;
        } else if (hour >= 1 && hour <= 6) {
          hour += 12;
        } else if (hour < 12 && day == null) {
          final morning = DateTime(now.year, now.month, now.day, hour, minute);
          final evening = morning.add(const Duration(hours: 12));
          if (!morning.isAfter(now) && evening.isAfter(now)) hour += 12;
        }
    }
  }

  final found = at != null || day != null || hour != null || repeat != null;
  return (
    found
        ? WhenResult(
            day: day, hour: hour, minute: minute, repeat: repeat, at: at)
        : null,
    text.trim(),
  );
}

DateTime _dateFor(int dayOfMonth, int month, DateTime today) {
  var date = DateTime(today.year, month, dayOfMonth);
  if (date.isBefore(today)) date = DateTime(today.year + 1, month, dayOfMonth);
  return date;
}

DateTime _nextWeekday(
  DateTime today,
  int weekday,
  DateTime now, {
  bool allowToday = false,
}) {
  var d = today;
  if (!allowToday) d = d.add(const Duration(days: 1));
  while (d.weekday != weekday) {
    d = d.add(const Duration(days: 1));
  }
  return d;
}

/// Tidies a title: drops linking words left at either end, extra spaces and
/// punctuation, and starts with a capital letter.
String cleanTitle(String text) {
  var t = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  final edge = RegExp(
    r'^(?:to|about|that|for|ki|ka|ke|ko|on|at|by|ye|yeh|mujhe|please|ek|a)\s+|\s+(?:to|on|at|by|for|ko|ki|ka|ke|hai|please|ko\s+yaad|mujhe)$',
    caseSensitive: false,
  );
  String before;
  do {
    before = t;
    t = t.replaceAll(edge, '').trim();
    t = t.replaceAll(RegExp(r'^[,:;.\-–]+|[,:;.\-–!]+$'), '').trim();
  } while (t != before);
  if (t.isEmpty) return t;
  return t[0].toUpperCase() + t.substring(1);
}

/// Which items a "show my tasks" message asks for.
enum PlanListScope { today, tomorrow, all }

final _listPatterns = <(RegExp, PlanListScope?)>[
  (
    RegExp(
      r'^(?:what\s+are\s+|show\s+|list\s+|show\s+me\s+)?(?:all\s+)?(?:my\s+)?(?:tasks|reminders|alarms|to-?dos|to-?do\s+list|plans?)(?:\s+for)?(?:\s+(today|tomorrow))?\s*\??$',
      caseSensitive: false,
    ),
    null
  ),
  (
    RegExp(
      r'^(?:what(?:\x27s|\s+is)\s+)?(?:on\s+)?(?:my\s+)?(?:plan|schedule)\s+(?:for\s+)?(today|tomorrow)\s*\??$',
      caseSensitive: false,
    ),
    null
  ),
  (
    RegExp(
      r'^(?:mere\s+|meri\s+)?(?:tasks?|reminders?|alarms?|kaam)\s*(?:dikhao|batao|kya\s+(?:hai|hain))?\s*\??$',
      caseSensitive: false,
    ),
    PlanListScope.all
  ),
  (
    RegExp(
      r'^(aaj|kal)\s+(?:ke|ka)\s+(?:kaam|tasks?|plan|reminders?)\s*(?:kya\s+(?:hai|hain)|batao|dikhao)?\s*\??$',
      caseSensitive: false,
    ),
    null
  ),
];

/// Reads "show my tasks", "what's my plan for tomorrow", "aaj ke kaam".
PlanListScope? parsePlanList(String message) {
  final text = message.trim();
  for (final (pattern, fixed) in _listPatterns) {
    final m = pattern.firstMatch(text);
    if (m == null) continue;
    if (fixed != null) return fixed;
    final word = m.groupCount >= 1 ? m.group(1)?.toLowerCase() : null;
    return switch (word) {
      'today' || 'aaj' => PlanListScope.today,
      'tomorrow' || 'kal' => PlanListScope.tomorrow,
      _ => PlanListScope.all,
    };
  }
  return null;
}
