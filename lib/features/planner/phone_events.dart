import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/planner/phone_calendar.dart';

/// One event from the phone calendar (read only).
class EventTile extends StatelessWidget {
  const EventTile({super.key, required this.event, this.showDay = false});

  final CalendarEvent event;
  final bool showDay;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final day = MaterialLocalizations.of(context).formatShortMonthDay(event.start);
    return Card(
      color: AurixColors.surface,
      margin: const EdgeInsets.only(bottom: AurixSpacing.sm),
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          dense: true,
          leading: const Icon(Icons.event, color: AurixColors.cyan),
          title: Text(event.title,
              maxLines: 2, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            [
              if (showDay) day,
              eventTime(event),
              if (event.calendar.isNotEmpty) event.calendar,
            ].join(' · '),
            style: textTheme.bodySmall
                ?.copyWith(color: AurixColors.textSecondary),
          ),
        ),
      ),
    );
  }
}

/// Today's (or a day's) phone calendar section, or the card that turns it on.
List<Widget> phoneEventsSection(
  BuildContext context,
  WidgetRef ref,
  List<CalendarEvent> events, {
  required String title,
  bool showDay = false,
  bool offerTurnOn = false,
}) {
  final state = ref.watch(phoneEventsProvider);
  final textTheme = Theme.of(context).textTheme;
  if (!state.enabled) {
    if (!offerTurnOn) return const [];
    return [
      const SizedBox(height: AurixSpacing.md),
      Card(
        key: const Key('planner-calendar-offer'),
        color: AurixColors.surface,
        child: Padding(
          padding: const EdgeInsets.all(AurixSpacing.md),
          child: Row(
            children: [
              const Icon(Icons.event_available, color: AurixColors.cyan),
              const SizedBox(width: AurixSpacing.md),
              Expanded(
                child: Text(
                  'See your phone calendar events here too. They stay on '
                  'your phone.',
                  style: textTheme.bodySmall,
                ),
              ),
              TextButton(
                key: const Key('planner-calendar-on'),
                onPressed: () async {
                  final ok = await ref
                      .read(phoneEventsProvider.notifier)
                      .setEnabled(true);
                  if (!ok && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Calendar permission was not given.'),
                      ),
                    );
                  }
                },
                child: const Text('Show'),
              ),
            ],
          ),
        ),
      ),
    ];
  }
  if (events.isEmpty) return const [];
  return [
    Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
      child: Text(title,
          key: const Key('planner-calendar-title'),
          style: textTheme.titleSmall),
    ),
    for (final e in events) EventTile(event: e, showDay: showDay),
  ];
}
