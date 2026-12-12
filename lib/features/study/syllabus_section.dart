import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/study/exams.dart';
import '../../core/study/flashcards.dart' show studyClockProvider;
import '../../core/study/subject_time.dart';
import '../../core/study/syllabus.dart';
import '../../core/study/timetable.dart';
import 'chapter_quiz.dart';

/// Study → Syllabus: chapters of each subject, ticked as studied and then
/// revised, with how much is done.
class SyllabusSection extends ConsumerWidget {
  const SyllabusSection({super.key});

  Future<void> _add(BuildContext context, WidgetRef ref, [String? subject]) async {
    final now = ref.read(studyClockProvider)();
    final r = await showDialog<(String, List<String>)>(
      context: context,
      builder: (_) => _ChaptersDialog(
        subject: subject,
        subjects: {
          ...syllabusSubjects(ref.read(syllabusProvider)),
          ...studySubjects(
              ref.read(examsProvider), ref.read(timetableProvider), now),
        }.toList(),
      ),
    );
    if (r == null) return;
    final n =
        await ref.read(syllabusProvider.notifier).addChapters(r.$1, r.$2);
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content: Text(n == 0
                ? 'Those chapters are already there.'
                : 'Added $n chapter${n == 1 ? '' : 's'} to ${r.$1}.')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final all = ref.watch(syllabusProvider);
    final control = ref.read(syllabusProvider.notifier);
    final secondary =
        textTheme.bodySmall?.copyWith(color: AurixColors.textSecondary);
    return Column(
      key: const Key('study-syllabus'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('Syllabus', style: textTheme.titleMedium)),
            TextButton.icon(
              key: const Key('syllabus-add'),
              onPressed: () => _add(context, ref),
              icon: const Icon(Icons.add),
              label: const Text('Add chapters'),
            ),
          ],
        ),
        if (all.isEmpty)
          Text(
            'Add each subject\'s chapters (paste the list) and tick them '
            'as you study and revise. Exams then show how much is done.',
            key: const Key('syllabus-empty'),
            style: secondary,
          ),
        for (final subject in syllabusSubjects(all))
          Builder(builder: (context) {
            final p = progressOf(all, subject);
            final chapters = [
              for (final c in all)
                if (c.subject.toLowerCase() == subject.toLowerCase()) c,
            ];
            return Card(
              key: Key('syllabus-subject-$subject'),
              color: AurixColors.surface,
              margin: const EdgeInsets.only(bottom: AurixSpacing.sm),
              child: Material(
                type: MaterialType.transparency,
                child: ExpansionTile(
                  key: Key('syllabus-open-$subject'),
                  shape: const Border(),
                  title: Text(subject),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: p.total == 0 ? 0 : p.studied / p.total,
                          minHeight: 6,
                          backgroundColor: AurixColors.surfaceHigh,
                          color: AurixColors.cyan,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${p.studied} of ${p.total} studied · '
                        '${p.revised} revised (${percentOf(p)}%)',
                        key: Key('syllabus-progress-$subject'),
                        style: secondary,
                      ),
                    ],
                  ),
                  children: [
                    for (final c in chapters)
                      ListTile(
                        key: Key('chapter-${c.id}'),
                        dense: true,
                        leading: Icon(
                          switch (c.state) {
                            ChapterState.todo => Icons.radio_button_unchecked,
                            ChapterState.done => Icons.check_circle_outline,
                            ChapterState.revised => Icons.verified_outlined,
                          },
                          color: switch (c.state) {
                            ChapterState.todo => AurixColors.textSecondary,
                            ChapterState.done => AurixColors.cyan,
                            ChapterState.revised => AurixColors.success,
                          },
                        ),
                        title: Text(c.name),
                        subtitle: Text(c.state.label, style: secondary),
                        onTap: () => control.setState(c.id, c.state.next),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              key: Key('chapter-quiz-${c.id}'),
                              tooltip: 'Quiz me',
                              icon: const Icon(Icons.quiz_outlined, size: 18),
                              onPressed: () =>
                                  startChapterQuiz(context, ref, c),
                            ),
                            IconButton(
                              key: Key('chapter-delete-${c.id}'),
                              tooltip: 'Remove',
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: () => control.remove(c.id),
                            ),
                          ],
                        ),
                      ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        key: Key('syllabus-more-$subject'),
                        onPressed: () => _add(context, ref, subject),
                        icon: const Icon(Icons.playlist_add),
                        label: const Text('More chapters'),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(
                          left: 16, right: 16, bottom: AurixSpacing.sm),
                      child: Text('Tap a chapter: not started → studied → '
                          'revised.', style: secondary),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}

class _ChaptersDialog extends StatefulWidget {
  const _ChaptersDialog({this.subject, required this.subjects});

  final String? subject;
  final List<String> subjects;

  @override
  State<_ChaptersDialog> createState() => _ChaptersDialogState();
}

class _ChaptersDialogState extends State<_ChaptersDialog> {
  late final _subject = TextEditingController(text: widget.subject ?? '');
  final _list = TextEditingController();

  @override
  void dispose() {
    _subject.dispose();
    _list.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chapters = splitChapters(_list.text);
    return AlertDialog(
      title: const Text('Add chapters'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('syllabus-subject'),
              controller: _subject,
              maxLength: 40,
              decoration: const InputDecoration(labelText: 'Subject'),
              onChanged: (_) => setState(() {}),
            ),
            if (widget.subject == null && widget.subjects.isNotEmpty)
              Wrap(
                spacing: 6,
                children: [
                  for (final s in widget.subjects.take(8))
                    ActionChip(
                      key: Key('syllabus-pick-$s'),
                      label: Text(s),
                      onPressed: () => setState(() => _subject.text = s),
                    ),
                ],
              ),
            TextField(
              key: const Key('syllabus-list'),
              controller: _list,
              minLines: 4,
              maxLines: 8,
              decoration: const InputDecoration(
                labelText: 'Chapters, one per line',
                hintText: '1. Climate\n2. Soil Resources\n3. Natural Vegetation',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: AurixSpacing.xs),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '${chapters.length} chapter${chapters.length == 1 ? '' : 's'}',
                key: const Key('syllabus-count'),
                style: Theme.of(context).textTheme.bodySmall,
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
          key: const Key('syllabus-save'),
          onPressed: _subject.text.trim().isEmpty || chapters.isEmpty
              ? null
              : () => Navigator.pop(context, (_subject.text.trim(), chapters)),
          child: const Text('Add'),
        ),
      ],
    );
  }
}
