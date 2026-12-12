import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ai/ai_types.dart';
import '../ai/aurix_gateway.dart';
import '../goals/goals.dart';
import '../money/money.dart';
import '../planner/planner.dart';
import '../settings/settings_controller.dart';
import '../study/ai_study.dart';
import '../study/exams.dart';
import '../study/subject_time.dart';

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// The last 7 days (today included), oldest first.
List<DateTime> lastSevenDays(DateTime now) => [
      for (var i = 6; i >= 0; i--)
        DateTime(now.year, now.month, now.day - i),
    ];

/// One week in numbers. Everything is counted on the phone.
@immutable
class WeekStats {
  const WeekStats({
    required this.days,
    required this.tasksDone,
    required this.focusMinutes,
    required this.habitTicks,
    required this.habitTarget,
    required this.bestStreak,
    required this.bestHabit,
    required this.spent,
    required this.spentWeekBefore,
    required this.overdue,
    this.subjects = const [],
    this.neglected = const [],
  });

  final List<DateTime> days;

  /// Tasks finished on each day.
  final List<int> tasksDone;

  /// Focus minutes on each day.
  final List<int> focusMinutes;
  final int habitTicks;

  /// How many habit ticks the week could have had.
  final int habitTarget;
  final int bestStreak;
  final String bestHabit;
  final int spent;
  final int spentWeekBefore;

  /// Open items whose time has passed.
  final int overdue;

  /// Focus minutes per subject this week, most first.
  final List<(String, int)> subjects;

  /// Subjects with an exam in the next 14 days and no focus time this week.
  final List<String> neglected;

  int get totalTasks => tasksDone.fold(0, (a, b) => a + b);
  int get totalFocus => focusMinutes.fold(0, (a, b) => a + b);
  int get habitPercent =>
      habitTarget == 0 ? 0 : (habitTicks * 100 / habitTarget).round();

  /// The plain-number summary sent to the AI for tips (no titles or notes).
  String forAi() => [
        'Tasks finished this week: $totalTasks (by day, oldest first: ${tasksDone.join(', ')}).',
        'Focus minutes: $totalFocus (by day: ${focusMinutes.join(', ')}).',
        'Habits done: $habitTicks of $habitTarget ($habitPercent%). Best streak: $bestStreak days.',
        'Overdue open tasks: $overdue.',
        if (subjects.isNotEmpty)
          'Focus by subject: ${subjects.map((e) => '${e.$1} ${e.$2} min').join(', ')}.',
        if (neglected.isNotEmpty)
          'Exams soon with no focus time this week: ${neglected.join(', ')}.',
        'Money spent: ${rupees(spent)} (week before: ${rupees(spentWeekBefore)}).',
      ].join('\n');
}

WeekStats weekStats({
  required List<PlanItem> planner,
  required GoalsState goals,
  required List<MoneyItem> money,
  required SharedPreferences prefs,
  required DateTime now,
  List<Exam> exams = const [],
}) {
  final days = lastSevenDays(now);
  final start = days.first;
  final tasks = [
    for (final d in days)
      planner
          .where((i) => i.done && i.doneAt != null && _day(i.doneAt!) == d)
          .length,
  ];
  final focus = [
    for (final d in days)
      prefs.getInt('study.minutes.${d.year}-${d.month}-${d.day}') ?? 0,
  ];
  var ticks = 0, target = 0, best = 0;
  var bestName = '';
  for (final h in goals.habits) {
    for (final d in days) {
      if (!h.on(d) || d.isBefore(_day(h.createdAt))) continue;
      target++;
      if (goals.checked(h.id, d)) ticks++;
    }
    final s = goals.streak(h, now);
    if (s > best) {
      best = s;
      bestName = h.name;
    }
  }
  int spentBetween(DateTime from, DateTime to) => money
      .where((m) => !m.earned && !m.at.isBefore(from) && m.at.isBefore(to))
      .fold(0, (a, m) => a + m.paise);
  final end = DateTime(now.year, now.month, now.day + 1);
  return WeekStats(
    days: days,
    tasksDone: tasks,
    focusMinutes: focus,
    habitTicks: ticks,
    habitTarget: target,
    bestStreak: best,
    bestHabit: bestName,
    spent: spentBetween(start, end),
    spentWeekBefore:
        spentBetween(start.subtract(const Duration(days: 7)), start),
    overdue: planner.where((i) => isOverdue(i, now)).length,
    subjects: subjectMinutes(prefs, days),
    neglected: [
      for (final e in neglectedExams(exams, subjectMinutes(prefs, days), now))
        e.subject,
    ],
  );
}

final weekStatsProvider = Provider<WeekStats>((ref) => weekStats(
      planner: ref.watch(plannerProvider),
      goals: ref.watch(goalsProvider),
      money: ref.watch(moneyProvider),
      prefs: ref.watch(sharedPreferencesProvider),
      now: ref.watch(plannerClockProvider)(),
      exams: ref.watch(examsProvider),
    ));

/// Short plain lines about the week, worked out on the phone.
List<String> weekHighlights(WeekStats s) {
  final best = s.tasksDone.indexOf(s.tasksDone.reduce((a, b) => a > b ? a : b));
  const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  return [
    if (s.totalTasks > 0)
      '${s.totalTasks} task${s.totalTasks == 1 ? '' : 's'} done; best day ${names[s.days[best].weekday - 1]}.'
    else
      'No tasks ticked off this week yet.',
    if (s.totalFocus > 0) '${s.totalFocus} minutes of focus.',
    if (s.subjects.isNotEmpty)
      'Most studied: ${s.subjects.first.$1} (${s.subjects.first.$2} min).',
    if (s.neglected.isNotEmpty)
      'No focus time yet for ${s.neglected.join(', ')}, with the exam coming soon.',
    if (s.habitTarget > 0)
      'Habits: ${s.habitPercent}% done${s.bestStreak > 1 ? ', best streak ${s.bestStreak} days (${s.bestHabit})' : ''}.',
    if (s.overdue > 0)
      '${s.overdue} overdue item${s.overdue == 1 ? '' : 's'} in Planner.',
    if (s.spent > 0 || s.spentWeekBefore > 0)
      s.spent <= s.spentWeekBefore
          ? 'Spent ${rupees(s.spent)}, ${rupees(s.spentWeekBefore - s.spent)} less than the week before.'
          : 'Spent ${rupees(s.spent)}, ${rupees(s.spent - s.spentWeekBefore)} more than the week before.',
  ];
}

const _tipsSystem =
    'You are AURIX, a friendly study and life coach for an Indian school '
    'student. Given numbers about their week, reply with exactly 3 short, '
    'specific, kind tips for next week as a numbered list. No preamble.';

/// Three tips from the AI, based on the numbers only. Throws
/// [StudyAiException] when no AI key is set up.
Future<String> weekTips(Ref ref, WeekStats s, String language) async {
  final (text, engine) = await askOnce(
    ref.read(aiGatewayProvider),
    _tipsSystem,
    '${s.forAi()}\n\n$language',
  );
  if (engine == AiEngine.offline || engine == AiEngine.demo || engine == null) {
    throw const StudyAiException(
        'Tips need a free Gemini or Groq key. Add one in Settings → AI keys.');
  }
  return text.trim();
}

final weekTipsProvider = Provider<Future<String> Function(WeekStats, String)>(
    (ref) => (s, language) => weekTips(ref, s, language));
