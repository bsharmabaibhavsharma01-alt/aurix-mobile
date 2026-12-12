import 'package:flutter/material.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/planner/planner.dart';
import '../../core/planner/phone_calendar.dart';
import '../../core/planner/reminders.dart';

const _monthNames = [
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

/// Items that fall on [day], repeating ones included.
List<PlanItem> itemsOn(List<PlanItem> items, DateTime day) => [
      for (final i in items)
        if (i.due != null && _fallsOn(i, day)) i,
    ];

bool _fallsOn(PlanItem i, DateTime day) {
  final due = i.due!;
  final start = DateTime(due.year, due.month, due.day);
  final d = DateTime(day.year, day.month, day.day);
  if (i.repeat == RepeatRule.none) return d == start;
  if (d.isBefore(start)) return false;
  return switch (i.repeat) {
    RepeatRule.daily => true,
    RepeatRule.weekdays => d.weekday <= DateTime.friday,
    RepeatRule.weekly => d.weekday == due.weekday,
    RepeatRule.none => false,
  };
}

/// A month grid with dots on days that have items, and that day's list.
class CalendarView extends StatefulWidget {
  const CalendarView({
    super.key,
    required this.items,
    required this.now,
    required this.selected,
    required this.onSelect,
    required this.tileBuilder,
    this.eventsOn,
    this.eventBuilder,
  });

  /// Phone calendar events on a day, when shown.
  final List<CalendarEvent> Function(DateTime day)? eventsOn;
  final Widget Function(CalendarEvent)? eventBuilder;

  final List<PlanItem> items;
  final DateTime now;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;
  final Widget Function(PlanItem) tileBuilder;

  @override
  State<CalendarView> createState() => _CalendarViewState();
}

class _CalendarViewState extends State<CalendarView> {
  late DateTime _month = DateTime(widget.selected.year, widget.selected.month);

  void _shift(int months) => setState(
        () => _month = DateTime(_month.year, _month.month + months),
      );

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final first = _month;
    final daysInMonth = DateTime(first.year, first.month + 1, 0).day;
    final lead = first.weekday - 1; // Monday first.
    final cells = lead + daysInMonth;
    final rows = (cells / 7).ceil();
    final today = DateTime(widget.now.year, widget.now.month, widget.now.day);
    final dayItems =
        itemsOn(widget.items, widget.selected).where((i) => !i.done).toList();
    final dayEvents = widget.eventBuilder == null
        ? const <CalendarEvent>[]
        : widget.eventsOn?.call(widget.selected) ?? const <CalendarEvent>[];

    return ListView(
      key: const Key('planner-calendar'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        Row(
          children: [
            IconButton(
              key: const Key('calendar-prev'),
              tooltip: 'Previous month',
              onPressed: () => _shift(-1),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                '${_monthNames[first.month - 1]} ${first.year}',
                key: const Key('calendar-month'),
                textAlign: TextAlign.center,
                style: textTheme.titleMedium,
              ),
            ),
            IconButton(
              key: const Key('calendar-next'),
              tooltip: 'Next month',
              onPressed: () => _shift(1),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Row(
          children: [
            for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
              Expanded(
                child: Text(
                  d,
                  textAlign: TextAlign.center,
                  style: textTheme.labelSmall?.copyWith(
                    color: AurixColors.textSecondary,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        for (var r = 0; r < rows; r++)
          Row(
            children: [
              for (var c = 0; c < 7; c++)
                Expanded(
                  child: () {
                    final n = r * 7 + c - lead + 1;
                    if (n < 1 || n > daysInMonth) {
                      return const SizedBox(height: 44);
                    }
                    final day = DateTime(first.year, first.month, n);
                    final selected = day == widget.selected;
                    final isToday = day == today;
                    final count =
                        itemsOn(widget.items, day).where((i) => !i.done).length +
                            (widget.eventsOn?.call(day).length ?? 0);
                    return InkWell(
                      key: Key('calendar-day-$n'),
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => widget.onSelect(day),
                      child: Container(
                        height: 44,
                        margin: const EdgeInsets.all(1),
                        decoration: BoxDecoration(
                          color: selected
                              ? AurixColors.purple.withValues(alpha: 0.45)
                              : null,
                          borderRadius: BorderRadius.circular(12),
                          border: isToday
                              ? Border.all(color: AurixColors.cyan)
                              : null,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text('$n', style: textTheme.bodyMedium),
                            if (count > 0)
                              Container(
                                width: 5,
                                height: 5,
                                margin: const EdgeInsets.only(top: 2),
                                decoration: const BoxDecoration(
                                  color: AurixColors.cyan,
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  }(),
                ),
            ],
          ),
        const SizedBox(height: 12),
        if (dayItems.isEmpty && dayEvents.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              'Nothing on this day.',
              key: const Key('calendar-empty'),
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: AurixColors.textSecondary,
              ),
            ),
          )
        else ...[
          for (final i in dayItems) widget.tileBuilder(i),
          for (final e in dayEvents) widget.eventBuilder!(e),
        ],
      ],
    );
  }
}
