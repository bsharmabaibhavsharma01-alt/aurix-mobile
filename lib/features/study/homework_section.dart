import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/planner/planner.dart';
import '../../core/study/exams.dart';
import '../../core/study/flashcards.dart' show studyClockProvider;
import '../../core/study/homework.dart';
import '../../core/study/subject_time.dart';
import '../../core/study/timetable.dart';
import '../planner/plan_format.dart';

/// Study → Homework: open homework (Planner tasks marked as homework),
/// soonest first, with a quick add that finds the next class.
class HomeworkSection extends ConsumerWidget {
  const HomeworkSection({super.key});

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final now = ref.read(studyClockProvider)();
    final r = await showDialog<(String, String, DateTime)>(
      context: context,
      builder: (_) => _HomeworkDialog(
        subjects: studySubjects(
            ref.read(examsProvider), ref.read(timetableProvider), now),
        timetable: ref.read(timetableProvider),
        now: now,
      ),
    );
    if (r == null) return;
    final (subject, what, due) = r;
    final hw = HomeworkRequest(
        subject: subject, what: what, due: due, fromTimetable: false);
    final planner = ref.read(plannerProvider.notifier);
    await planner.add(
        planner.draft(hw.title, due: due, notes: homeworkNotes(subject)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final now = ref.watch(studyClockProvider)();
    final open = openHomework(ref.watch(plannerProvider));
    final secondary =
        textTheme.bodySmall?.copyWith(color: AurixColors.textSecondary);
    final today = DateTime(now.year, now.month, now.day);
    return Column(
      key: const Key('study-homework'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('Homework', style: textTheme.titleMedium)),
            TextButton.icon(
              key: const Key('homework-add'),
              onPressed: () => _add(context, ref),
              icon: const Icon(Icons.add),
              label: const Text('Add homework'),
            ),
          ],
        ),
        if (open.isEmpty)
          Text(
            'No homework pending. Add it here, or tell AURIX "maths '
            'homework ex 5.2" and it is due at your next Maths class.',
            key: const Key('homework-empty'),
            style: secondary,
          ),
        for (final i in open)
          Card(
            key: Key('homework-${i.id}'),
            color: AurixColors.surface,
            margin: const EdgeInsets.only(bottom: AurixSpacing.xs),
            child: Material(
              type: MaterialType.transparency,
              child: CheckboxListTile(
                key: Key('homework-done-${i.id}'),
                dense: true,
                controlAffinity: ListTileControlAffinity.leading,
                value: false,
                onChanged: (_) =>
                    ref.read(plannerProvider.notifier).toggleDone(i.id),
                title: Text(i.title),
                subtitle: Text(
                  'Due ${whenText(i, now)}',
                  style: secondary?.copyWith(
                    color: i.due != null && i.due!.isBefore(today)
                        ? AurixColors.warning
                        : null,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _HomeworkDialog extends StatefulWidget {
  const _HomeworkDialog({
    required this.subjects,
    required this.timetable,
    required this.now,
  });

  final List<String> subjects;
  final List<ClassSlot> timetable;
  final DateTime now;

  @override
  State<_HomeworkDialog> createState() => _HomeworkDialogState();
}

class _HomeworkDialogState extends State<_HomeworkDialog> {
  final _subject = TextEditingController();
  final _what = TextEditingController();
  DateTime? _picked;

  @override
  void dispose() {
    _subject.dispose();
    _what.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final subject = _subject.text.trim();
    final (auto, fromTable) =
        homeworkDue(subject, widget.timetable, widget.now);
    final due = _picked ?? auto;
    final dateText = MaterialLocalizations.of(context).formatMediumDate(due);
    return AlertDialog(
      title: const Text('Add homework'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: const Key('homework-subject'),
              controller: _subject,
              maxLength: 40,
              decoration: const InputDecoration(labelText: 'Subject'),
              onChanged: (_) => setState(() {}),
            ),
            if (widget.subjects.isNotEmpty)
              Wrap(
                spacing: 6,
                children: [
                  for (final s in widget.subjects.take(8))
                    ActionChip(
                      key: Key('homework-pick-$s'),
                      label: Text(s),
                      onPressed: () => setState(() => _subject.text = s),
                    ),
                ],
              ),
            TextField(
              key: const Key('homework-what'),
              controller: _what,
              maxLength: 60,
              decoration: const InputDecoration(
                  labelText: 'What to do', hintText: 'e.g. Exercise 5.2'),
              onChanged: (_) => setState(() {}),
            ),
            Material(
              type: MaterialType.transparency,
              child: ListTile(
                key: const Key('homework-date'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event),
                title: Text('Due $dateText'),
                subtitle: Text(_picked != null
                    ? 'Picked by you'
                    : (fromTable
                        ? 'Your next $subject class'
                        : 'Tomorrow (no class found in the timetable)')),
                onTap: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: due,
                    firstDate: DateTime(
                        widget.now.year, widget.now.month, widget.now.day),
                    lastDate: widget.now.add(const Duration(days: 365)),
                  );
                  if (d != null) setState(() => _picked = d);
                },
              ),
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
          key: const Key('homework-save'),
          onPressed: subject.isEmpty && _what.text.trim().isEmpty
              ? null
              : () => Navigator.pop(
                  context, (subject, _what.text.trim(), due)),
          child: const Text('Add'),
        ),
      ],
    );
  }
}
