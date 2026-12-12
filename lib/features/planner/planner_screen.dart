import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/planner/planner.dart';
import '../../core/widgets/aurix_background.dart';
import 'calendar_view.dart';
import 'phone_events.dart';
import '../../core/planner/phone_calendar.dart';
import 'plan_editor.dart';
import 'plan_format.dart';

/// Which list the Planner shows.
enum PlannerView { today, upcoming, calendar, done }

/// Planner tab: today's tasks, reminders and alarms, what is coming, a
/// month calendar, and finished items.
class PlannerScreen extends ConsumerStatefulWidget {
  const PlannerScreen({super.key});

  @override
  ConsumerState<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends ConsumerState<PlannerScreen> {
  PlannerView _view = PlannerView.today;
  DateTime? _calendarDay;

  @override
  void initState() {
    super.initState();
    // Phone calendar events may have changed since last time.
    Future.microtask(() {
      if (mounted) ref.read(phoneEventsProvider.notifier).refresh();
    });
  }

  void _toast(String text, {SnackBarAction? action}) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text), action: action));

  Future<void> _add() async {
    final item = await showPlanEditor(
      context,
      day: _view == PlannerView.calendar ? _calendarDay : null,
    );
    if (item == null || !mounted) return;
    final result = await ref.read(plannerProvider.notifier).add(item);
    if (!mounted) return;
    final now = ref.read(plannerClockProvider)();
    _toast(plannedLine(item, now, result).replaceAll('**', ''));
  }

  Future<void> _edit(PlanItem item) async {
    final changed = await showPlanEditor(context, item: item);
    if (changed == null || !mounted) return;
    await ref.read(plannerProvider.notifier).update(changed);
  }

  Future<void> _remove(PlanItem item) async {
    final planner = ref.read(plannerProvider.notifier);
    await planner.remove(item.id);
    if (!mounted) return;
    _toast(
      'Deleted "${item.title}".',
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () => planner.add(item),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(plannerProvider);
    final now = ref.watch(plannerClockProvider)();
    final textTheme = Theme.of(context).textTheme;

    final today = todayItems(items, now);
    final phone = ref.watch(phoneEventsProvider);
    final todayStart = DateTime(now.year, now.month, now.day);
    final todayEvents = phone.on(now);
    final soonEvents = [
      for (var d = 1; d <= 7; d++)
        ...phone
            .on(todayStart.add(Duration(days: d)))
            .where((e) => !e.on(todayStart.add(Duration(days: d - 1)))),
    ];
    final upcoming = upcomingItems(items, now);
    final someday = somedayItems(items);
    final done = items.where((i) => i.done).toList();

    Widget list(List<PlanItem> shown,
            {String? empty, List<Widget>? extra, bool hasMore = false}) =>
        ListView(
          key: Key('planner-list-${_view.name}'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            if (shown.isEmpty && !hasMore)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 48),
                child: Text(
                  empty ?? 'Nothing here.',
                  key: const Key('planner-empty'),
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: AurixColors.textSecondary,
                  ),
                ),
              ),
            for (final i in shown)
              PlanTile(
                item: i,
                now: now,
                onToggle: () =>
                    ref.read(plannerProvider.notifier).toggleDone(i.id),
                onTap: () => _edit(i),
                onDelete: () => _remove(i),
              ),
            ...?extra,
          ],
        );

    final body = switch (_view) {
      PlannerView.today => list(
          today,
          empty: 'Nothing planned for today.\nTap + or tell AURIX: '
              '"remind me to call Ma at 5 pm".',
          hasMore: todayEvents.isNotEmpty || someday.isNotEmpty,
          extra: [
            ...phoneEventsSection(context, ref, todayEvents,
                title: 'From your phone calendar', offerTurnOn: true),
            if (someday.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
                child: Text('No date', style: textTheme.titleSmall),
              ),
              for (final i in someday)
                PlanTile(
                  item: i,
                  now: now,
                  onToggle: () =>
                      ref.read(plannerProvider.notifier).toggleDone(i.id),
                  onTap: () => _edit(i),
                  onDelete: () => _remove(i),
                ),
            ],
          ],
        ),
      PlannerView.upcoming => list(
          upcoming,
          empty: 'Nothing planned after today.',
          hasMore: soonEvents.isNotEmpty,
          extra: phoneEventsSection(context, ref, soonEvents,
              title: 'Phone calendar, next 7 days', showDay: true),
        ),
      PlannerView.calendar => CalendarView(
          items: items,
          eventsOn: phone.on,
          eventBuilder: (e) => EventTile(event: e),
          now: now,
          selected: _calendarDay ?? DateTime(now.year, now.month, now.day),
          onSelect: (d) => setState(() => _calendarDay = d),
          tileBuilder: (i) => PlanTile(
            item: i,
            now: now,
            onToggle: () => ref.read(plannerProvider.notifier).toggleDone(i.id),
            onTap: () => _edit(i),
            onDelete: () => _remove(i),
          ),
        ),
      PlannerView.done => list(
          done,
          empty: 'Finished items show here.',
          extra: [
            if (done.isNotEmpty)
              TextButton.icon(
                key: const Key('planner-clear-done'),
                onPressed: () async {
                  final n =
                      await ref.read(plannerProvider.notifier).clearDone();
                  if (mounted) _toast('Removed $n finished items.');
                },
                icon: const Icon(Icons.cleaning_services_outlined),
                label: const Text('Remove finished items'),
              ),
          ],
        ),
    };

    return Scaffold(
      key: const Key('screen-planner'),
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton(
        key: const Key('planner-add'),
        tooltip: 'Add',
        backgroundColor: AurixColors.purple,
        foregroundColor: Colors.white,
        onPressed: _add,
        child: const Icon(Icons.add),
      ),
      body: AurixBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Text('Planner', style: textTheme.headlineSmall),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    for (final (view, label, count) in [
                      (
                        PlannerView.today,
                        'Today',
                        today.length + todayEvents.length,
                      ),
                      (PlannerView.upcoming, 'Upcoming', upcoming.length),
                      (PlannerView.calendar, 'Calendar', 0),
                      (PlannerView.done, 'Done', done.length),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: AurixSpacing.sm),
                        child: ChoiceChip(
                          key: Key('planner-tab-${view.name}'),
                          label: Text(count > 0 ? '$label  $count' : label),
                          selected: _view == view,
                          selectedColor:
                              AurixColors.purple.withValues(alpha: 0.4),
                          onSelected: (_) => setState(() => _view = view),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(child: body),
            ],
          ),
        ),
      ),
    );
  }
}

/// One planner row: tick box, title, when, and its kind.
class PlanTile extends StatelessWidget {
  const PlanTile({
    super.key,
    required this.item,
    required this.now,
    required this.onToggle,
    required this.onTap,
    required this.onDelete,
  });

  final PlanItem item;
  final DateTime now;
  final VoidCallback onToggle;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final late = isOverdue(item, now);
    return Dismissible(
      key: Key('plan-${item.id}'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDelete(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        color: AurixColors.danger.withValues(alpha: 0.3),
        child: const Icon(Icons.delete_outline),
      ),
      child: Card(
        color: AurixColors.surface,
        margin: const EdgeInsets.only(bottom: AurixSpacing.sm),
        child: ListTile(
          onTap: onTap,
          leading: Checkbox(
            key: Key('plan-done-${item.id}'),
            value: item.done,
            onChanged: (_) => onToggle(),
            activeColor: AurixColors.success,
          ),
          title: Text(
            item.title,
            style: textTheme.bodyLarge?.copyWith(
              decoration: item.done ? TextDecoration.lineThrough : null,
              color: item.done
                  ? AurixColors.textSecondary
                  : AurixColors.textPrimary,
              fontWeight: item.important ? FontWeight.w600 : null,
            ),
          ),
          subtitle: Text(
            [
              whenText(item, now),
              if (late) 'late',
              if (item.notes.isNotEmpty) item.notes,
            ].join(' · '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(
              color: late ? AurixColors.warning : AurixColors.textSecondary,
            ),
          ),
          trailing: Icon(
            switch (item.kind) {
              PlanKind.task =>
                item.important ? Icons.star : Icons.check_circle_outline,
              PlanKind.reminder => Icons.notifications_active_outlined,
              PlanKind.alarm => Icons.alarm,
            },
            color: item.kind == PlanKind.alarm
                ? AurixColors.cyan
                : (item.important ? AurixColors.warning : AurixColors.purple),
          ),
        ),
      ),
    );
  }
}
