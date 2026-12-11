import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/goals/goals.dart';
import '../../core/safety/safety.dart';
import '../../core/safety/safety_ui.dart';
import '../../core/widgets/aurix_background.dart';

const _dayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

/// Habits with daily ticks and streaks, and goals with progress.
class GoalsScreen extends ConsumerStatefulWidget {
  const GoalsScreen({super.key});

  @override
  ConsumerState<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends ConsumerState<GoalsScreen> {
  bool _goals = false;

  Future<void> _addHabit([Habit? habit]) async {
    final result = await showDialog<(String, int, TimeOfDay?)>(
      context: context,
      builder: (_) => _HabitDialog(habit: habit),
    );
    if (result == null) return;
    final (name, days, time) = result;
    final ctrl = ref.read(goalsProvider.notifier);
    final remindAt = time == null ? null : time.hour * 60 + time.minute;
    if (habit == null) {
      await ctrl.addHabit(name, days: days, remindAt: remindAt);
    } else {
      await ctrl.updateHabit(
        habit.copyWith(
          name: name,
          days: days,
          remindAt: remindAt,
          clearRemind: remindAt == null,
        ),
      );
    }
  }

  Future<void> _addGoal() async {
    final result = await showDialog<(String, String, DateTime?)>(
      context: context,
      builder: (_) => const _GoalDialog(),
    );
    if (result == null) return;
    await ref
        .read(goalsProvider.notifier)
        .addGoal(result.$1, why: result.$2, target: result.$3);
  }

  Future<void> _delete(String title, Future<void> Function() remove) async {
    final ok = await gateAction(
      context,
      ref,
      ActionKind.deleteData,
      title: 'Delete "$title"?',
      detail: 'Its history will be deleted too.',
      confirmLabel: 'Delete',
    );
    if (ok) await remove();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(goalsProvider);
    final now = ref.watch(goalsClockProvider)();
    final today = DateTime(now.year, now.month, now.day);
    final textTheme = Theme.of(context).textTheme;
    final dueToday = state.habits.where((h) => h.on(today)).toList();
    final doneToday = dueToday.where((h) => state.checked(h.id, today)).length;

    return Scaffold(
      key: const Key('screen-goals'),
      appBar: AppBar(
        backgroundColor: AurixColors.background,
        surfaceTintColor: Colors.transparent,
        title: const Text('Goals and habits'),
      ),
      floatingActionButton: FloatingActionButton(
        key: const Key('goals-add'),
        tooltip: _goals ? 'New goal' : 'New habit',
        backgroundColor: AurixColors.purple,
        foregroundColor: Colors.white,
        onPressed: _goals ? _addGoal : _addHabit,
        child: const Icon(Icons.add),
      ),
      body: AurixBackground(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            SegmentedButton<bool>(
              key: const Key('goals-mode'),
              segments: const [
                ButtonSegment(value: false, label: Text('Habits')),
                ButtonSegment(value: true, label: Text('Goals')),
              ],
              selected: {_goals},
              onSelectionChanged: (s) => setState(() => _goals = s.first),
            ),
            const SizedBox(height: AurixSpacing.lg),
            if (!_goals) ...[
              if (dueToday.isNotEmpty)
                Text(
                  'Today: $doneToday of ${dueToday.length} done',
                  key: const Key('habits-today'),
                  style: textTheme.titleSmall,
                ),
              if (state.habits.isEmpty)
                _empty(textTheme, 'No habits yet. Add one like "Read 20 '
                    'pages" or "Drink 8 glasses of water", with an optional '
                    'reminder.'),
              for (final h in state.habits)
                Card(
                  key: Key('habit-${h.id}'),
                  color: AurixColors.surface,
                  margin: const EdgeInsets.only(top: AurixSpacing.sm),
                  child: Padding(
                    padding: const EdgeInsets.all(AurixSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap: () => _addHabit(h),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(h.name, style: textTheme.titleSmall),
                                    Text(
                                      [
                                        h.daysLabel,
                                        if (h.remindAt != null)
                                          'reminder ${TimeOfDay(hour: h.remindAt! ~/ 60, minute: h.remindAt! % 60).format(context)}',
                                        '🔥 ${state.streak(h, today)} day streak',
                                      ].join(' · '),
                                      key: Key('habit-info-${h.id}'),
                                      style: textTheme.bodySmall?.copyWith(
                                        color: AurixColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            IconButton(
                              key: Key('habit-delete-${h.id}'),
                              tooltip: 'Delete',
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: () => _delete(
                                h.name,
                                () => ref
                                    .read(goalsProvider.notifier)
                                    .removeHabit(h.id),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AurixSpacing.sm),
                        // The last 7 days; tap a day to tick or untick it.
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            for (var i = 6; i >= 0; i--)
                              () {
                                final d = today.subtract(Duration(days: i));
                                final on = h.on(d);
                                final ticked = state.checked(h.id, d);
                                return InkWell(
                                  key: Key('habit-${h.id}-day-$i'),
                                  borderRadius: BorderRadius.circular(20),
                                  onTap: on
                                      ? () => ref
                                          .read(goalsProvider.notifier)
                                          .toggle(h.id, d)
                                      : null,
                                  child: Column(
                                    children: [
                                      Text(
                                        _dayLetters[d.weekday - 1],
                                        style: textTheme.labelSmall?.copyWith(
                                          color: i == 0
                                              ? AurixColors.cyan
                                              : AurixColors.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Icon(
                                        ticked
                                            ? Icons.check_circle
                                            : (on
                                                ? Icons.radio_button_unchecked
                                                : Icons.remove),
                                        size: 28,
                                        color: ticked
                                            ? AurixColors.success
                                            : AurixColors.textSecondary,
                                      ),
                                    ],
                                  ),
                                );
                              }(),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ] else ...[
              if (state.goals.isEmpty)
                _empty(textTheme, 'No goals yet. Add one like "Score 90% in '
                    'preboards" with a date, and move the slider as you go.'),
              for (final g in state.goals)
                Card(
                  key: Key('goal-${g.id}'),
                  color: AurixColors.surface,
                  margin: const EdgeInsets.only(top: AurixSpacing.sm),
                  child: Padding(
                    padding: const EdgeInsets.all(AurixSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                g.done ? '✅ ${g.title}' : g.title,
                                style: textTheme.titleSmall,
                              ),
                            ),
                            Text('${g.progress}%',
                                key: Key('goal-progress-${g.id}')),
                            IconButton(
                              key: Key('goal-delete-${g.id}'),
                              tooltip: 'Delete',
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: () => _delete(
                                g.title,
                                () => ref
                                    .read(goalsProvider.notifier)
                                    .removeGoal(g.id),
                              ),
                            ),
                          ],
                        ),
                        if (g.why.isNotEmpty || g.target != null)
                          Text(
                            [
                              if (g.why.isNotEmpty) g.why,
                              if (g.target != null)
                                () {
                                  final left = DateTime(g.target!.year,
                                          g.target!.month, g.target!.day)
                                      .difference(today)
                                      .inDays;
                                  return left < 0
                                      ? 'target date passed'
                                      : (left == 0
                                          ? 'due today'
                                          : '$left days left');
                                }(),
                            ].join(' · '),
                            style: textTheme.bodySmall?.copyWith(
                              color: AurixColors.textSecondary,
                            ),
                          ),
                        Slider(
                          key: Key('goal-slider-${g.id}'),
                          value: g.progress.toDouble(),
                          max: 100,
                          divisions: 20,
                          label: '${g.progress}%',
                          onChanged: (v) => ref
                              .read(goalsProvider.notifier)
                              .updateGoal(g.copyWith(progress: v.round())),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _empty(TextTheme t, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Text(
          text,
          key: const Key('goals-empty'),
          textAlign: TextAlign.center,
          style: t.bodyMedium?.copyWith(color: AurixColors.textSecondary),
        ),
      );
}

class _HabitDialog extends StatefulWidget {
  const _HabitDialog({this.habit});

  final Habit? habit;

  @override
  State<_HabitDialog> createState() => _HabitDialogState();
}

class _HabitDialogState extends State<_HabitDialog> {
  late final _name = TextEditingController(text: widget.habit?.name ?? '');
  late int _days = widget.habit?.days ?? everyDay;
  late TimeOfDay? _time = widget.habit?.remindAt == null
      ? null
      : TimeOfDay(
          hour: widget.habit!.remindAt! ~/ 60,
          minute: widget.habit!.remindAt! % 60,
        );

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.habit == null ? 'New habit' : 'Edit habit'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                key: const Key('habit-name'),
                controller: _name,
                autofocus: true,
                decoration: const InputDecoration(hintText: 'Read 20 pages'),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 4,
                children: [
                  for (var w = 1; w <= 7; w++)
                    FilterChip(
                      key: Key('habit-day-$w'),
                      label: Text(_dayLetters[w - 1]),
                      selected: _days & dayBit(w) != 0,
                      onSelected: (on) => setState(
                        () => _days = on ? _days | dayBit(w) : _days & ~dayBit(w),
                      ),
                    ),
                ],
              ),
              TextButton.icon(
                key: const Key('habit-time'),
                onPressed: () async {
                  final t = await showTimePicker(
                    context: context,
                    initialTime: _time ?? const TimeOfDay(hour: 20, minute: 0),
                  );
                  if (t != null) setState(() => _time = t);
                },
                icon: const Icon(Icons.notifications_none),
                label: Text(_time == null ? 'Add a reminder' : 'Reminder ${_time!.format(context)}'),
              ),
              if (_time != null)
                TextButton(
                  key: const Key('habit-no-time'),
                  onPressed: () => setState(() => _time = null),
                  child: const Text('No reminder'),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('habit-save'),
            onPressed: () {
              if (_name.text.trim().isEmpty) return;
              Navigator.pop(context, (_name.text, _days, _time));
            },
            child: const Text('Save'),
          ),
        ],
      );
}

class _GoalDialog extends StatefulWidget {
  const _GoalDialog();

  @override
  State<_GoalDialog> createState() => _GoalDialogState();
}

class _GoalDialogState extends State<_GoalDialog> {
  final _title = TextEditingController();
  final _why = TextEditingController();
  DateTime? _target;

  @override
  void dispose() {
    _title.dispose();
    _why.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('New goal'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('goal-title'),
              controller: _title,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'Score 90% in preboards'),
            ),
            TextField(
              key: const Key('goal-why'),
              controller: _why,
              decoration: const InputDecoration(hintText: 'Why it matters (optional)'),
            ),
            TextButton.icon(
              key: const Key('goal-date'),
              onPressed: () async {
                final now = DateTime.now();
                final d = await showDatePicker(
                  context: context,
                  initialDate: now,
                  firstDate: DateTime(now.year - 1),
                  lastDate: DateTime(now.year + 10),
                );
                if (d != null) setState(() => _target = d);
              },
              icon: const Icon(Icons.event_outlined),
              label: Text(_target == null
                  ? 'Target date (optional)'
                  : '${_target!.day}/${_target!.month}/${_target!.year}'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('goal-save'),
            onPressed: () {
              if (_title.text.trim().isEmpty) return;
              Navigator.pop(context, (_title.text, _why.text, _target));
            },
            child: const Text('Save'),
          ),
        ],
      );
}
