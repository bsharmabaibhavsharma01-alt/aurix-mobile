import 'package:aurix/core/goals/goals.dart';
import 'package:aurix/core/planner/phone_calendar.dart';
import 'package:aurix/core/planner/planner.dart';
import 'package:aurix/core/widgets_home/home_widget.dart';
import 'package:flutter_test/flutter_test.dart';

final now = DateTime(2026, 12, 12, 9);

PlanItem _item(String id, String title, {DateTime? due, bool timed = true}) =>
    PlanItem(
      id: id,
      title: title,
      createdAt: now,
      kind: PlanKind.reminder,
      due: due,
      hasTime: timed,
    );

void main() {
  test('An empty day says so', () {
    final s = widgetSummary(
        planner: const [], events: const [], goals: const GoalsState(), now: now);
    expect(s.title, 'Today, 0 items');
    expect(s.lines.single, contains('Nothing planned'));
  });

  test('Plans and events are mixed in time order; habits come last', () {
    final s = widgetSummary(
      planner: [
        _item('a', 'Revise physics', due: DateTime(2026, 12, 12, 17)),
        _item('b', 'Buy pens', due: DateTime(2026, 12, 12), timed: false),
      ],
      events: [
        CalendarEvent(
          title: 'Maths tuition',
          start: DateTime(2026, 12, 12, 16),
          end: DateTime(2026, 12, 12, 17),
        ),
        CalendarEvent(
          title: 'Tomorrow thing',
          start: DateTime(2026, 12, 13, 16),
          end: DateTime(2026, 12, 13, 17),
        ),
      ],
      goals: GoalsState(habits: [
        Habit(id: 'h', name: 'Read 20 pages', createdAt: now),
      ]),
      now: now,
    );
    expect(s.title, 'Today, 3 items');
    expect(s.lines, [
      '4:00 PM  📅 Maths tuition',
      '5:00 PM  Revise physics',
      'Buy pens',
      '🔥 Habit left: Read 20 pages',
    ]);
    expect(s, widgetSummary(
      planner: [
        _item('a', 'Revise physics', due: DateTime(2026, 12, 12, 17)),
        _item('b', 'Buy pens', due: DateTime(2026, 12, 12), timed: false),
      ],
      events: [
        CalendarEvent(
          title: 'Maths tuition',
          start: DateTime(2026, 12, 12, 16),
          end: DateTime(2026, 12, 12, 17),
        ),
      ],
      goals: GoalsState(habits: [
        Habit(id: 'h', name: 'Read 20 pages', createdAt: now),
      ]),
      now: now,
    ), reason: 'same text means same summary');
  });

  test('A busy day is cut to five lines with a count', () {
    final s = widgetSummary(
      planner: [
        for (var i = 0; i < 8; i++)
          _item('$i', 'Task $i', due: DateTime(2026, 12, 12, 10 + i)),
      ],
      events: const [],
      goals: GoalsState(habits: [
        Habit(id: 'h1', name: 'A', createdAt: now),
        Habit(id: 'h2', name: 'B', createdAt: now),
      ]),
      now: now,
    );
    expect(s.lines, hasLength(6));
    expect(s.lines[4], '+4 more');
    expect(s.lines.last, '🔥 2 habits left today');
  });
}
