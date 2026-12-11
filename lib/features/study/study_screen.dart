import 'package:flutter/material.dart';

import '../../core/widgets/coming_soon_view.dart';

/// Study tab: explanations, quizzes, flashcards and focus timer (Month 3).
class StudyScreen extends StatelessWidget {
  const StudyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ComingSoonView(
      key: Key('screen-study'),
      title: 'Study assistant',
      icon: Icons.school_outlined,
      description: 'Simple explanations, quizzes, flashcards and a '
          'Pomodoro focus timer.',
      arrives: 'Month 3',
    );
  }
}
