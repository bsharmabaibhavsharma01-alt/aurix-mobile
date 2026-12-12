import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/study/exams.dart';
import '../../core/study/flashcards.dart' show studyClockProvider;
import '../../core/study/marks.dart';
import '../../core/study/subject_time.dart';
import '../../core/study/timetable.dart';

/// Study → Marks: test results, the average for each subject and overall,
/// and how far it is from the target.
class MarksSection extends ConsumerWidget {
  const MarksSection({super.key});

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final now = ref.read(studyClockProvider)();
    final r = await showDialog<(String, double, double, String)>(
      context: context,
      builder: (_) => _MarkDialog(
        subjects: studySubjects(
            ref.read(examsProvider), ref.read(timetableProvider), now),
      ),
    );
    if (r == null) return;
    await ref
        .read(marksProvider.notifier)
        .add(r.$1, r.$2, r.$3, name: r.$4);
  }

  Future<void> _target(BuildContext context, WidgetRef ref) async {
    final controller =
        TextEditingController(text: '${ref.read(marksTargetProvider)}');
    final v = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Your target'),
        content: TextField(
          key: const Key('marks-target-field'),
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(suffixText: '%'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('marks-target-save'),
            onPressed: () =>
                Navigator.pop(context, int.tryParse(controller.text.trim())),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (v != null) await ref.read(marksTargetProvider.notifier).set(v);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final marks = ref.watch(marksProvider);
    final target = ref.watch(marksTargetProvider);
    final overall = overallPercent(marks);
    final subjects = subjectAverages(marks);
    final secondary =
        textTheme.bodySmall?.copyWith(color: AurixColors.textSecondary);
    return Column(
      key: const Key('study-marks'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('Marks', style: textTheme.titleMedium)),
            ActionChip(
              key: const Key('marks-target'),
              label: Text('Target $target%'),
              onPressed: () => _target(context, ref),
            ),
            TextButton.icon(
              key: const Key('marks-add'),
              onPressed: () => _add(context, ref),
              icon: const Icon(Icons.add),
              label: const Text('Add'),
            ),
          ],
        ),
        if (marks.isEmpty)
          Text(
            'Add your test marks to see the average for each subject and '
            'how close you are to $target%. Or tell AURIX "maths mein 42/50 '
            'aaye".',
            key: const Key('marks-empty'),
            style: secondary,
          )
        else ...[
          Text(
            'Overall ${percentText(overall!)} · '
            '${overall >= target ? 'on target' : '${percentText(target - overall)} to go'}',
            key: const Key('marks-overall'),
            style: textTheme.titleSmall?.copyWith(
              color: overall >= target
                  ? AurixColors.success
                  : AurixColors.warning,
            ),
          ),
          const SizedBox(height: AurixSpacing.sm),
          for (final (name, avg, _) in subjects)
            Padding(
              key: Key('marks-subject-$name'),
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 96,
                    child: Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyMedium),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: (avg / 100).clamp(0, 1),
                        minHeight: 8,
                        backgroundColor: AurixColors.surfaceHigh,
                        color: avg >= target
                            ? AurixColors.success
                            : AurixColors.purple,
                      ),
                    ),
                  ),
                  const SizedBox(width: AurixSpacing.sm),
                  Text(
                    '${percentText(avg)}'
                    '${switch (subjectTrend(marks, name)) {
                      null => '',
                      final t when t > 0.5 => ' ↑',
                      final t when t < -0.5 => ' ↓',
                      _ => '',
                    }}',
                    style: secondary,
                  ),
                ],
              ),
            ),
          const SizedBox(height: AurixSpacing.xs),
          for (final m in marks.take(5))
            Material(
              type: MaterialType.transparency,
              child: ListTile(
                key: Key('marks-${m.id}'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(
                    '${m.subject}${m.name.isEmpty ? '' : ' · ${m.name}'}'),
                subtitle: Text(
                  '${marksNumber(m.got)} / ${marksNumber(m.outOf)} '
                  '(${percentText(m.percent)}) · '
                  '${MaterialLocalizations.of(context).formatShortDate(m.date)}',
                  style: secondary,
                ),
                trailing: IconButton(
                  key: Key('marks-delete-${m.id}'),
                  tooltip: 'Remove',
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () =>
                      ref.read(marksProvider.notifier).remove(m.id),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class _MarkDialog extends StatefulWidget {
  const _MarkDialog({required this.subjects});

  final List<String> subjects;

  @override
  State<_MarkDialog> createState() => _MarkDialogState();
}

class _MarkDialogState extends State<_MarkDialog> {
  final _subject = TextEditingController();
  final _got = TextEditingController();
  final _outOf = TextEditingController(text: '100');
  final _name = TextEditingController();

  @override
  void dispose() {
    _subject.dispose();
    _got.dispose();
    _outOf.dispose();
    _name.dispose();
    super.dispose();
  }

  String? get _problem {
    final got = double.tryParse(_got.text.trim());
    final out = double.tryParse(_outOf.text.trim());
    if (_got.text.trim().isEmpty) return null;
    if (got == null || out == null || out <= 0) return 'Write the marks as numbers.';
    if (got > out) return 'Marks cannot be more than the total.';
    return null;
  }

  bool get _ok =>
      _subject.text.trim().isNotEmpty &&
      double.tryParse(_got.text.trim()) != null &&
      _problem == null;

  @override
  Widget build(BuildContext context) {
    final problem = _problem;
    return AlertDialog(
      title: const Text('Add test marks'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('marks-subject'),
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
                      key: Key('marks-pick-$s'),
                      label: Text(s),
                      onPressed: () => setState(() => _subject.text = s),
                    ),
                ],
              ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('marks-got'),
                    controller: _got,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Marks'),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: AurixSpacing.md),
                Expanded(
                  child: TextField(
                    key: const Key('marks-out-of'),
                    controller: _outOf,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Out of'),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            TextField(
              key: const Key('marks-name'),
              controller: _name,
              maxLength: 40,
              decoration: const InputDecoration(
                  labelText: 'Test name (optional)', hintText: 'Unit test 2'),
            ),
            if (problem != null)
              Text(problem,
                  key: const Key('marks-problem'),
                  style: const TextStyle(color: AurixColors.warning)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          key: const Key('marks-save'),
          onPressed: _ok
              ? () => Navigator.pop(context, (
                    _subject.text.trim(),
                    double.parse(_got.text.trim()),
                    double.parse(_outOf.text.trim()),
                    _name.text.trim(),
                  ))
              : null,
          child: const Text('Add'),
        ),
      ],
    );
  }
}
