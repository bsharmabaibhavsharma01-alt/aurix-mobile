import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/study/exams.dart';
import '../../core/study/flashcards.dart' show studyClockProvider;
import '../../core/study/syllabus.dart';

/// Study → Exams: countdown to each paper and a revision plan for Planner.
class ExamsSection extends ConsumerWidget {
  const ExamsSection({super.key});

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final r = await showDialog<(String, DateTime, bool)>(
      context: context,
      builder: (_) => _ExamDialog(today: ref.read(studyClockProvider)()),
    );
    if (r == null) return;
    final control = ref.read(examsProvider.notifier);
    final exam = await control.add(r.$1, r.$2);
    if (!r.$3) return;
    final n = await control.addReminders(exam);
    if (n > 0 && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content: Text(n == 2
                ? 'Reminders set for a week before and the evening before.'
                : 'Reminder set for the evening before.')));
    }
  }

  Future<void> _plan(BuildContext context, WidgetRef ref) async {
    final today = ref.read(studyClockProvider)();
    final plan = revisionPlan(ref.read(examsProvider), today);
    if (plan.isEmpty) return;
    final days = {for (final p in plan) p.$1}.length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add a revision plan?'),
        content: Text(
          '${plan.length} revision tasks over $days days go into Planner, '
          'up to two subjects a day, and the day before each exam is for '
          'that subject only. Exam days stay free.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('exam-plan-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Add to Planner'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final n = await ref.read(examsProvider.notifier).addPlanToPlanner();
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(n == 0
              ? 'The plan is already in Planner.'
              : 'Added $n revision tasks to Planner.'),
        ));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final today = ref.watch(studyClockProvider)();
    final exams = upcomingExams(ref.watch(examsProvider), today);
    final syllabus = ref.watch(syllabusProvider);
    final secondary =
        textTheme.bodySmall?.copyWith(color: AurixColors.textSecondary);
    return Column(
      key: const Key('study-exams'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('Exams', style: textTheme.titleMedium)),
            TextButton.icon(
              key: const Key('exam-add'),
              onPressed: () => _add(context, ref),
              icon: const Icon(Icons.add),
              label: const Text('Add exam'),
            ),
          ],
        ),
        if (exams.isEmpty)
          Text(
            'Add your exam dates to see a countdown and get a day-by-day '
            'revision plan.',
            key: const Key('exam-empty'),
            style: secondary,
          ),
        for (final e in exams)
          Card(
            key: Key('exam-${e.id}'),
            color: AurixColors.surface,
            margin: const EdgeInsets.only(bottom: AurixSpacing.sm),
            child: Material(
              type: MaterialType.transparency,
              child: ListTile(
                dense: true,
                leading: CircleAvatar(
                  backgroundColor: daysUntil(e, today) <= 3
                      ? AurixColors.warning.withValues(alpha: 0.25)
                      : AurixColors.purple.withValues(alpha: 0.3),
                  child: Text(
                    '${daysUntil(e, today)}',
                    style: textTheme.titleSmall,
                  ),
                ),
                title: Text(e.subject),
                subtitle: Text(
                  '${MaterialLocalizations.of(context).formatMediumDate(e.day)} · ${whenExam(e, today)}'
                  '${switch (progressOf(syllabus, e.subject)) {
                    final p when p.total > 0 => ' · syllabus ${percentOf(p)}%',
                    _ => '',
                  }}',
                  style: secondary,
                ),
                trailing: IconButton(
                  key: Key('exam-delete-${e.id}'),
                  tooltip: 'Remove',
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () =>
                      ref.read(examsProvider.notifier).remove(e.id),
                ),
              ),
            ),
          ),
        if (exams.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              key: const Key('exam-plan'),
              onPressed: () => _plan(context, ref),
              icon: const Icon(Icons.auto_awesome_outlined),
              label: const Text('Make revision plan'),
            ),
          ),
      ],
    );
  }
}

class _ExamDialog extends StatefulWidget {
  const _ExamDialog({required this.today});

  final DateTime today;

  @override
  State<_ExamDialog> createState() => _ExamDialogState();
}

class _ExamDialogState extends State<_ExamDialog> {
  final _subject = TextEditingController();
  DateTime? _date;
  bool _remind = true;

  @override
  void dispose() {
    _subject.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add exam'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('exam-subject'),
            controller: _subject,
            maxLength: 40,
            decoration: const InputDecoration(labelText: 'Subject'),
            onChanged: (_) => setState(() {}),
          ),
          Material(
            type: MaterialType.transparency,
            child: ListTile(
              key: const Key('exam-date'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: Text(_date == null
                  ? 'Pick the date'
                  : MaterialLocalizations.of(context).formatMediumDate(_date!)),
              onTap: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: widget.today,
                  firstDate: widget.today,
                  lastDate: widget.today.add(const Duration(days: 730)),
                );
                if (d != null) setState(() => _date = d);
              },
            ),
          ),
          Material(
            type: MaterialType.transparency,
            child: CheckboxListTile(
              key: const Key('exam-remind'),
              contentPadding: EdgeInsets.zero,
              value: _remind,
              onChanged: (v) => setState(() => _remind = v ?? true),
              title: const Text('Remind me a week before and the evening '
                  'before (8 PM)'),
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
          key: const Key('exam-save'),
          onPressed: _subject.text.trim().isEmpty || _date == null
              ? null
              : () => Navigator.pop(
                  context, (_subject.text.trim(), _date!, _remind)),
          child: const Text('Add'),
        ),
      ],
    );
  }
}
