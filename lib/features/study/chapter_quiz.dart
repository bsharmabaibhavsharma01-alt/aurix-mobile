import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ai/ai_gateway.dart';
import '../../core/study/ai_study.dart';
import '../../core/study/syllabus.dart';
import 'quiz_screen.dart';

/// The topic sent to the AI for a chapter quiz.
String chapterQuizTopic(Chapter c) =>
    'ICSE Class 10 ${c.subject}: ${c.name}';

/// Makes a 5-question AI quiz on [chapter] and opens it. Shows a short
/// message when there is no AI key or the internet fails.
Future<void> startChapterQuiz(
  BuildContext context,
  WidgetRef ref,
  Chapter chapter,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      key: const Key('chapter-quiz-making'),
      content: Text('Making a quiz on ${chapter.name}…'),
    ));
  try {
    final qs = await generateQuiz(
      ref.read(aiGatewayProvider),
      topic: chapterQuizTopic(chapter),
    );
    messenger.hideCurrentSnackBar();
    await navigator.push(MaterialPageRoute<void>(
      builder: (_) => QuizScreen(title: chapter.name, questions: qs),
    ));
  } on StudyAiException catch (e) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(e.message)));
  } catch (_) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(
          content: Text('Could not make the quiz. Please try again.')));
  }
}
