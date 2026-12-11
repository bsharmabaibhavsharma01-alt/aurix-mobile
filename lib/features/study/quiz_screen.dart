import 'package:flutter/material.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/study/ai_study.dart';
import '../../core/widgets/aurix_background.dart';
import '../../core/widgets/aurix_button.dart';

/// Plays a multiple-choice quiz and shows the score with explanations.
class QuizScreen extends StatefulWidget {
  const QuizScreen({super.key, required this.title, required this.questions});

  final String title;
  final List<QuizQuestion> questions;

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  int _index = 0;
  int? _picked;
  final List<int> _answers = [];

  void _next() {
    setState(() {
      _answers.add(_picked!);
      _index++;
      _picked = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final qs = widget.questions;
    final finished = _index >= qs.length;
    final score = [
      for (var i = 0; i < _answers.length; i++)
        if (_answers[i] == qs[i].answer) 1,
    ].length;

    return Scaffold(
      key: const Key('screen-quiz'),
      appBar: AppBar(
        backgroundColor: AurixColors.background,
        surfaceTintColor: Colors.transparent,
        title: Text(widget.title),
      ),
      body: AurixBackground(
        child: finished
            ? ListView(
                padding: const EdgeInsets.all(AurixSpacing.lg),
                children: [
                  Text(
                    'Score: $score / ${qs.length}',
                    key: const Key('quiz-score'),
                    textAlign: TextAlign.center,
                    style: textTheme.headlineSmall,
                  ),
                  const SizedBox(height: AurixSpacing.sm),
                  Text(
                    score == qs.length
                        ? 'Perfect! 🎉'
                        : (score * 2 >= qs.length
                            ? 'Good work. Look at the ones you missed.'
                            : 'Keep going. Revise these and try again.'),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AurixSpacing.lg),
                  for (var i = 0; i < qs.length; i++)
                    Card(
                      color: AurixColors.surface,
                      child: ListTile(
                        leading: Icon(
                          _answers[i] == qs[i].answer
                              ? Icons.check_circle
                              : Icons.cancel,
                          color: _answers[i] == qs[i].answer
                              ? AurixColors.success
                              : AurixColors.danger,
                        ),
                        title: Text(qs[i].question),
                        subtitle: Text(
                          [
                            'Answer: ${qs[i].options[qs[i].answer]}',
                            if (qs[i].why.isNotEmpty) qs[i].why,
                          ].join('\n'),
                        ),
                      ),
                    ),
                  const SizedBox(height: AurixSpacing.lg),
                  AurixButton(
                    key: const Key('quiz-done'),
                    label: 'Finish',
                    expand: true,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              )
            : ListView(
                padding: const EdgeInsets.all(AurixSpacing.lg),
                children: [
                  LinearProgressIndicator(
                    value: _index / qs.length,
                    color: AurixColors.purple,
                    backgroundColor: AurixColors.surfaceHigh,
                  ),
                  const SizedBox(height: AurixSpacing.md),
                  Text(
                    'Question ${_index + 1} of ${qs.length}',
                    style: textTheme.labelMedium?.copyWith(
                      color: AurixColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AurixSpacing.sm),
                  Text(
                    qs[_index].question,
                    key: const Key('quiz-question'),
                    style: textTheme.titleLarge,
                  ),
                  const SizedBox(height: AurixSpacing.lg),
                  for (var o = 0; o < qs[_index].options.length; o++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AurixSpacing.sm),
                      child: Material(
                        color: _optionColor(o, qs[_index]),
                        borderRadius: BorderRadius.circular(AurixRadius.md),
                        child: InkWell(
                          key: Key('quiz-option-$o'),
                          borderRadius: BorderRadius.circular(AurixRadius.md),
                          onTap: _picked == null
                              ? () => setState(() => _picked = o)
                              : null,
                          child: Padding(
                            padding: const EdgeInsets.all(AurixSpacing.lg),
                            child: Text(
                              '${'ABCD'[o % 4]}.  ${qs[_index].options[o]}',
                              style: textTheme.bodyLarge,
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (_picked != null) ...[
                    if (qs[_index].why.isNotEmpty)
                      Text(
                        qs[_index].why,
                        key: const Key('quiz-why'),
                        style: textTheme.bodyMedium?.copyWith(
                          color: AurixColors.textSecondary,
                        ),
                      ),
                    const SizedBox(height: AurixSpacing.md),
                    AurixButton(
                      key: const Key('quiz-next'),
                      label: _index + 1 == qs.length ? 'See score' : 'Next',
                      expand: true,
                      onPressed: _next,
                    ),
                  ],
                ],
              ),
      ),
    );
  }

  Color _optionColor(int o, QuizQuestion q) {
    if (_picked == null) return AurixColors.surface;
    if (o == q.answer) return AurixColors.success.withValues(alpha: 0.35);
    if (o == _picked) return AurixColors.danger.withValues(alpha: 0.35);
    return AurixColors.surface;
  }
}
