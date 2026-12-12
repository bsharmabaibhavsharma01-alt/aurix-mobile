import '../planner/planner.dart';
import 'timetable.dart';

/// Notes that mark a Planner task as homework: "Homework · Maths".
const homeworkNote = 'Homework';

String homeworkNotes(String subject) =>
    subject.isEmpty ? homeworkNote : '$homeworkNote · $subject';

bool isHomework(PlanItem i) => i.notes.startsWith(homeworkNote);

/// The subject saved with a homework task, or ''.
String homeworkSubject(PlanItem i) {
  final n = i.notes;
  final dot = n.indexOf('·');
  return dot < 0 ? '' : n.substring(dot + 1).trim();
}

/// Open homework, the soonest due first; undated last.
List<PlanItem> openHomework(List<PlanItem> all) {
  final list = [for (final i in all) if (isHomework(i) && !i.done) i];
  list.sort((a, b) {
    if (a.due == null && b.due == null) return 0;
    if (a.due == null) return 1;
    if (b.due == null) return -1;
    return a.due!.compareTo(b.due!);
  });
  return list;
}

/// A homework to add, worked out from a message.
class HomeworkRequest {
  const HomeworkRequest({
    required this.subject,
    required this.what,
    required this.due,
    required this.fromTimetable,
  });

  final String subject;
  final String what;

  /// The day it is due.
  final DateTime due;

  /// True when the day came from the subject's next class.
  final bool fromTimetable;

  String get title => subject.isEmpty
      ? 'Homework: $what'
      : (what.isEmpty ? '$subject homework' : '$subject homework: $what');
}

final _hwWord =
    RegExp(r'\b(home ?work|hw|gruhkarya|grihkarya)\b', caseSensitive: false);
final _question = RegExp(
    r'\b(kya|kaun|kitna|kitne|what|which|show|list|pending|baaki|bacha|bachi|any|koi|left|remaining|due)\b|\?$',
    caseSensitive: false);

/// "pending homework?", "homework kya hai", "show my homework".
bool isHomeworkQuestion(String message) =>
    _hwWord.hasMatch(message) && _question.hasMatch(message.trim());

const _weekdays = {
  'monday': 1,
  'tuesday': 2,
  'wednesday': 3,
  'thursday': 4,
  'friday': 5,
  'saturday': 6,
  'sunday': 7,
  'somvar': 1,
  'mangalvar': 2,
  'budhvar': 3,
  'guruvar': 4,
  'shukravar': 5,
  'shanivar': 6,
  'ravivar': 7,
};

/// The day homework in [subject] is due: its next class after today, or
/// tomorrow when the timetable has none. The flag says which.
(DateTime, bool) homeworkDue(
  String subject,
  List<ClassSlot> timetable,
  DateTime now,
) {
  final today = DateTime(now.year, now.month, now.day);
  final mine = [
    for (final c in timetable)
      if (subject.isNotEmpty && c.subject.toLowerCase() == subject.toLowerCase())
        c,
  ];
  final next =
      nextClass(mine, DateTime(today.year, today.month, today.day, 23, 59));
  if (next != null) return (next.$2, true);
  return (today.add(const Duration(days: 1)), false);
}

/// "maths homework ex 5.2", "hw english essay for monday",
/// "science ka homework kal tak". Null when it isn't a homework to add.
HomeworkRequest? parseHomework(
  String message,
  List<String> subjects,
  List<ClassSlot> timetable,
  DateTime now,
) {
  if (!_hwWord.hasMatch(message) || isHomeworkQuestion(message)) return null;
  // "remind me to do homework at 5 pm" is a reminder, not a homework note.
  if (RegExp(r'\b(remind|reminder|alarm|yaad|baje)\b|\bat \d|\d\s*(am|pm)\b',
          caseSensitive: false)
      .hasMatch(message)) {
    return null;
  }
  var text = ' ${message.trim()} ';
  final lower = text.toLowerCase();

  // Subject: a known one, else the word just before "homework".
  var subject = '';
  for (final s in [...subjects]..sort((a, b) => b.length.compareTo(a.length))) {
    if (RegExp('\\b${RegExp.escape(s.toLowerCase())}\\b').hasMatch(lower)) {
      subject = s;
      text = text.replaceFirst(
          RegExp('\\b${RegExp.escape(s)}\\b', caseSensitive: false), ' ');
      break;
    }
  }
  if (subject.isEmpty) {
    final m = RegExp(r'\b([a-z]{3,})\s+(?:ka\s+|ki\s+|ke\s+)?(?:home ?work|hw)\b',
            caseSensitive: false)
        .firstMatch(text);
    const skip = {'add', 'set', 'new', 'the', 'and', 'for', 'aaj', 'kal', 'note', 'save'};
    if (m != null && !skip.contains(m.group(1)!.toLowerCase())) {
      final w = m.group(1)!;
      subject = w[0].toUpperCase() + w.substring(1).toLowerCase();
      text = text.replaceFirst(m.group(1)!, ' ');
    }
  }

  // Due day.
  final today = DateTime(now.year, now.month, now.day);
  DateTime? due;
  var fromTimetable = false;
  if (RegExp(r'\b(tomorrow|kal)\b', caseSensitive: false).hasMatch(text)) {
    due = today.add(const Duration(days: 1));
  } else if (RegExp(r'\b(today|aaj)\b', caseSensitive: false).hasMatch(text)) {
    due = today;
  } else {
    for (final e in _weekdays.entries) {
      if (RegExp('\\b${e.key}\\b', caseSensitive: false).hasMatch(text)) {
        var add = (e.value - today.weekday) % 7;
        if (add == 0) add = 7;
        due = today.add(Duration(days: add));
        break;
      }
    }
  }
  if (due == null) {
    final auto = homeworkDue(subject, timetable, now);
    due = auto.$1;
    fromTimetable = auto.$2;
  }


  // What is left is the work itself.
  final what = text
      .replaceAll(_hwWord, ' ')
      .replaceAll(
          RegExp(
              r'\b(add|set|note|save|my|mera|meri|ka|ki|ke|for|by|till|tak|due|on|to|do|is|hai|tomorrow|kal|today|aaj|monday|tuesday|wednesday|thursday|friday|saturday|sunday|somvar|mangalvar|budhvar|guruvar|shukravar|shanivar|ravivar|next class|class)\b',
              caseSensitive: false),
          ' ')
      .replaceAll(RegExp(r'^[\s:,.\-]+|[\s:,.\-]+$'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return HomeworkRequest(
    subject: subject,
    what: what.length > 60 ? what.substring(0, 60) : what,
    due: due,
    fromTimetable: fromTimetable,
  );
}
