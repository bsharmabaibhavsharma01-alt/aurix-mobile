import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../goals/goals.dart';
import '../planner/phone_calendar.dart';
import '../planner/planner.dart';
import '../settings/settings_controller.dart';
import '../study/exams.dart';
import '../study/homework.dart';
import '../study/syllabus.dart';
import '../study/today_plan.dart';

/// What the home-screen widget shows.
@immutable
class WidgetSummary {
  const WidgetSummary(this.title, this.lines);

  final String title;
  final List<String> lines;

  String get text => lines.join('\n');

  @override
  bool operator ==(Object other) =>
      other is WidgetSummary && other.title == title && other.text == text;

  @override
  int get hashCode => Object.hash(title, text);
}

String _time(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
}

/// Today's plan, phone calendar events and habits left, in at most 5
/// short lines, soonest first.
WidgetSummary widgetSummary({
  required List<PlanItem> planner,
  required List<CalendarEvent> events,
  required GoalsState goals,
  required DateTime now,
  String? studyLine,
}) {
  final timed = <(DateTime?, String)>[
    for (final i in todayItems(planner, now))
      (i.hasTime ? i.due : null, '${i.hasTime && i.due != null ? '${_time(i.due!)}  ' : ''}${i.title}'),
    for (final e in events.where((e) => e.on(now)))
      (e.allDay ? null : e.start,
          '${e.allDay ? '' : '${_time(e.start)}  '}📅 ${e.title}'),
  ]..sort((a, b) {
      if (a.$1 == null && b.$1 == null) return 0;
      if (a.$1 == null) return 1;
      if (b.$1 == null) return -1;
      return a.$1!.compareTo(b.$1!);
    });
  final habitsLeft = [
    for (final h in goals.habits)
      if (h.on(now) && !goals.checked(h.id, now)) h.name,
  ];
  final room = 5 - (habitsLeft.isEmpty ? 0 : 1) - (studyLine == null ? 0 : 1);
  final lines = <String>[
    for (final t in timed.take(room)) t.$2,
    if (timed.length > room) '+${timed.length - room} more',
    if (studyLine != null) studyLine,
    if (habitsLeft.isNotEmpty)
      habitsLeft.length == 1
          ? '🔥 Habit left: ${habitsLeft.first}'
          : '🔥 ${habitsLeft.length} habits left today',
  ];
  return WidgetSummary(
    'Today, ${timed.length} item${timed.length == 1 ? '' : 's'}',
    lines.isEmpty ? const ['Nothing planned. Tap to plan your day.'] : lines,
  );
}

/// Sends the summary to the widget. Android only; nothing on other phones.
abstract interface class WidgetSync {
  Future<void> push(WidgetSummary summary);
}

class ChannelWidgetSync implements WidgetSync {
  ChannelWidgetSync(this._ref);

  final Ref _ref;
  static const _channel = MethodChannel('aurix/widget');

  @override
  Future<void> push(WidgetSummary summary) async {
    final prefs = _ref.read(sharedPreferencesProvider);
    await prefs.setString('widget.title', summary.title);
    await prefs.setString('widget.lines', summary.text);
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('refresh');
    } catch (_) {
      // No widget support in this build: the saved text is used later.
    }
  }
}

final widgetSyncProvider =
    Provider<WidgetSync>((ref) => ChannelWidgetSync(ref));

/// One line about studying for the widget: today's first chapter and
/// homework due by tomorrow, or null when there is neither.
String? studyWidgetLine({
  required List<PlanStep> plan,
  required List<PlanItem> planner,
  required DateTime now,
}) {
  final tomorrow = DateTime(now.year, now.month, now.day + 1);
  final hw = openHomework(planner)
      .where((i) => i.due != null && !i.due!.isAfter(tomorrow))
      .length;
  final parts = [
    if (plan.isNotEmpty)
      '🎯 ${plan.first.revise ? 'Revise' : 'Study'} ${plan.first.chapter.name}',
    if (hw > 0) '📚 $hw homework due',
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

/// The current summary; changes whenever plans, events, habits or the
/// study plan change.
final widgetSummaryProvider = Provider<WidgetSummary>((ref) {
  final now = ref.watch(plannerClockProvider)();
  final planner = ref.watch(plannerProvider);
  return widgetSummary(
    planner: planner,
    events: ref.watch(phoneEventsProvider).events,
    goals: ref.watch(goalsProvider),
    now: now,
    studyLine: studyWidgetLine(
      plan: todayPlan(
          ref.watch(examsProvider), ref.watch(syllabusProvider), now),
      planner: planner,
      now: now,
    ),
  );
});
