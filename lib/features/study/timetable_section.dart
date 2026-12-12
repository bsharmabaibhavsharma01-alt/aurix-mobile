import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/study/flashcards.dart' show studyClockProvider;
import '../../core/study/timetable.dart';

/// Study → Timetable: the weekly school timetable, one day at a time.
class TimetableSection extends ConsumerStatefulWidget {
  const TimetableSection({super.key});

  @override
  ConsumerState<TimetableSection> createState() => _TimetableSectionState();
}

class _TimetableSectionState extends ConsumerState<TimetableSection> {
  int? _day;

  void _say(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _add(int day) async {
    final r = await showDialog<(String, int, int)>(
      context: context,
      builder: (_) => _ClassDialog(day: day),
    );
    if (r == null) return;
    final c = await ref.read(timetableProvider.notifier).add(r.$1, day, r.$2, r.$3);
    if (c == null || !mounted) return;
    final clash = ref.read(timetableProvider).where((o) => clashes(o, c));
    if (clash.isNotEmpty) {
      _say('Added. It overlaps with ${clash.first.subject} on '
          '${weekdayLong[day - 1]}.');
    }
  }

  Future<void> _copy(int from, int to) async {
    final n = await ref.read(timetableProvider.notifier).copyDay(from, to);
    if (!mounted) return;
    _say(n == 0
        ? '${weekdayLong[to - 1]} already has these classes.'
        : 'Copied $n classes to ${weekdayLong[to - 1]}.');
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final now = ref.watch(studyClockProvider)();
    final day = _day ?? now.weekday;
    final all = ref.watch(timetableProvider);
    final classes = classesOn(all, day);
    final current = day == now.weekday ? currentClass(all, now) : null;
    final secondary =
        textTheme.bodySmall?.copyWith(color: AurixColors.textSecondary);
    return Column(
      key: const Key('study-timetable'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('Timetable', style: textTheme.titleMedium)),
            if (classes.isNotEmpty)
              PopupMenuButton<int>(
                key: const Key('timetable-copy'),
                tooltip: 'Copy this day to…',
                icon: const Icon(Icons.copy_all_outlined),
                onSelected: (to) => _copy(day, to),
                itemBuilder: (_) => [
                  for (var d = 1; d <= 7; d++)
                    if (d != day)
                      PopupMenuItem(
                        key: Key('timetable-copy-$d'),
                        value: d,
                        child: Text('Copy to ${weekdayLong[d - 1]}'),
                      ),
                ],
              ),
            TextButton.icon(
              key: const Key('timetable-add'),
              onPressed: () => _add(day),
              icon: const Icon(Icons.add),
              label: const Text('Add class'),
            ),
          ],
        ),
        Wrap(
          spacing: 6,
          children: [
            for (var d = 1; d <= 7; d++)
              ChoiceChip(
                key: Key('timetable-day-$d'),
                label: Text(weekdayNames[d - 1]),
                selected: d == day,
                onSelected: (_) => setState(() => _day = d),
              ),
          ],
        ),
        const SizedBox(height: AurixSpacing.sm),
        if (classes.isEmpty)
          Text(
            all.isEmpty
                ? 'Add your school classes once, and AURIX shows the next '
                    'one on Home and answers "kal ka timetable?" in Chat.'
                : 'No classes on ${weekdayLong[day - 1]}.',
            key: const Key('timetable-empty'),
            style: secondary,
          ),
        for (final c in classes)
          Card(
            key: Key('timetable-${c.id}'),
            color: c.id == current?.id
                ? AurixColors.cyan.withValues(alpha: 0.15)
                : AurixColors.surface,
            margin: const EdgeInsets.only(bottom: AurixSpacing.xs),
            child: Material(
              type: MaterialType.transparency,
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.schedule, size: 20),
                title: Text(c.subject),
                subtitle: Text(
                  '${clockText(c.start)} – ${clockText(c.end)}'
                  '${c.id == current?.id ? ' · now' : ''}'
                  '${all.any((o) => clashes(o, c)) ? ' · overlaps' : ''}',
                  style: secondary,
                ),
                trailing: IconButton(
                  key: Key('timetable-delete-${c.id}'),
                  tooltip: 'Remove',
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () =>
                      ref.read(timetableProvider.notifier).remove(c.id),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ClassDialog extends StatefulWidget {
  const _ClassDialog({required this.day});

  final int day;

  @override
  State<_ClassDialog> createState() => _ClassDialogState();
}

class _ClassDialogState extends State<_ClassDialog> {
  final _subject = TextEditingController();
  final _start = TextEditingController();
  final _end = TextEditingController();

  @override
  void dispose() {
    _subject.dispose();
    _start.dispose();
    _end.dispose();
    super.dispose();
  }

  String? get _problem {
    final s = parseClock(_start.text), e = parseClock(_end.text);
    if (_start.text.trim().isEmpty || _end.text.trim().isEmpty) return null;
    if (s == null || e == null) return 'Write times like 9:40 or 2:30 pm.';
    if (e <= s) return 'The end time must be after the start.';
    return null;
  }

  bool get _ok =>
      _subject.text.trim().isNotEmpty &&
      parseClock(_start.text) != null &&
      parseClock(_end.text) != null &&
      _problem == null;

  @override
  Widget build(BuildContext context) {
    final problem = _problem;
    return AlertDialog(
      title: Text('Add class on ${weekdayLong[widget.day - 1]}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('timetable-subject'),
            controller: _subject,
            maxLength: 40,
            decoration: const InputDecoration(labelText: 'Subject'),
            onChanged: (_) => setState(() {}),
          ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('timetable-start'),
                  controller: _start,
                  decoration: const InputDecoration(
                      labelText: 'Starts', hintText: '8:00'),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: AurixSpacing.md),
              Expanded(
                child: TextField(
                  key: const Key('timetable-end'),
                  controller: _end,
                  decoration: const InputDecoration(
                      labelText: 'Ends', hintText: '8:40'),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
          if (problem != null)
            Padding(
              padding: const EdgeInsets.only(top: AurixSpacing.sm),
              child: Text(
                problem,
                key: const Key('timetable-problem'),
                style: const TextStyle(color: AurixColors.warning),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          key: const Key('timetable-save'),
          onPressed: _ok
              ? () => Navigator.pop(context, (
                    _subject.text.trim(),
                    parseClock(_start.text)!,
                    parseClock(_end.text)!,
                  ))
              : null,
          child: const Text('Add'),
        ),
      ],
    );
  }
}
