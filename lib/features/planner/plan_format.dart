import '../../core/planner/planner.dart';
import '../../core/planner/reminders.dart';
import '../home/greeting.dart';

/// "Today, 5:00 PM", "Tomorrow", "Mon 14 Dec, 8:00 AM", "Every day, 6:00 AM".
String whenText(PlanItem item, DateTime now) {
  final due = item.due;
  if (due == null) return 'No date';
  final time = item.hasTime ? formatTime(due) : null;
  if (item.repeat != RepeatRule.none) {
    final label = item.repeat == RepeatRule.weekly
        ? 'Every ${_weekdayShort[due.weekday - 1]}'
        : item.repeat.label;
    return time == null ? label : '$label, $time';
  }
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(due.year, due.month, due.day);
  final diff = day.difference(today).inDays;
  final dayText = switch (diff) {
    0 => 'Today',
    1 => 'Tomorrow',
    -1 => 'Yesterday',
    _ => '${_weekdayShort[due.weekday - 1]} ${due.day} '
        '${_monthShort[due.month - 1]}'
        '${due.year != now.year ? ' ${due.year}' : ''}',
  };
  return time == null ? dayText : '$dayText, $time';
}

/// One line for chat: "Reminder set: Call Ma, today at 5:00 PM."
String plannedLine(PlanItem item, DateTime now, RingResult result) {
  final when = whenText(item, now);
  final what = switch (item.kind) {
    PlanKind.alarm => 'Alarm set',
    PlanKind.reminder => 'Reminder set',
    PlanKind.task => 'Task added',
  };
  final ring = switch (result) {
    RingResult.scheduled => '',
    RingResult.none => '',
    RingResult.past => ' That time has already passed, so it will not ring.',
    RingResult.notAllowed =>
      ' Notifications are not allowed, so it will not ring. You can allow '
          'them in the phone settings.',
    RingResult.blocked => ' Ringing is blocked in Settings → Safety.',
  };
  return '$what: **${item.title}**'
      '${item.due == null ? '' : ' ($when)'}.$ring';
}

const _weekdayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _monthShort = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
