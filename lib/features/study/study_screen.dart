import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/ai/ai_gateway.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/study/ai_study.dart';
import '../../core/study/flashcards.dart';
import '../../core/study/focus_timer.dart';
import '../../core/widgets/aurix_background.dart';
import '../../core/widgets/aurix_button.dart';
import '../../core/widgets/aurix_card.dart';
import 'deck_screen.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/study/study_streak.dart';
import 'exams_section.dart';
import 'homework_section.dart';
import 'marks_section.dart';
import 'syllabus_section.dart';
import 'today_plan_card.dart';
import 'timetable_section.dart';
import 'focus_screen.dart';
import 'quiz_screen.dart';

/// Study tab: focus timer, flashcards and AI quizzes.
class StudyScreen extends ConsumerStatefulWidget {
  const StudyScreen({super.key});

  @override
  ConsumerState<StudyScreen> createState() => _StudyScreenState();
}

class _StudyScreenState extends ConsumerState<StudyScreen> {
  final _topic = TextEditingController();
  int _count = 5;
  String _level = 'medium';
  bool _making = false;

  @override
  void dispose() {
    _topic.dispose();
    super.dispose();
  }

  void _toast(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  void _open(Widget screen) => Navigator.of(context, rootNavigator: true)
      .push(MaterialPageRoute<void>(builder: (_) => screen));

  Future<void> _newDeck() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _NameDialog(),
    );
    if (name == null || name.trim().isEmpty || !mounted) return;
    final deck = await ref.read(flashcardsProvider.notifier).addDeck(name);
    if (mounted) _open(DeckScreen(deckId: deck.id));
  }

  Future<void> _quiz() async {
    final topic = _topic.text.trim();
    if (topic.isEmpty) {
      _toast('Write a topic first, like "Class 10 Chemistry: acids".');
      return;
    }
    setState(() => _making = true);
    try {
      final qs = await generateQuiz(
        ref.read(aiGatewayProvider),
        topic: topic,
        count: _count,
        level: _level,
      );
      if (mounted) _open(QuizScreen(title: topic, questions: qs));
    } on StudyAiException catch (e) {
      if (mounted) _toast(e.message);
    } catch (_) {
      if (mounted) _toast('Could not make the quiz. Please try again.');
    } finally {
      if (mounted) setState(() => _making = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final focus = ref.watch(focusTimerProvider);
    final cards = ref.watch(flashcardsProvider);
    final now = ref.watch(studyClockProvider)();
    final goal = ref.watch(dailyStudyGoalProvider);
    final streak = studyStreak(ref.watch(sharedPreferencesProvider), now);

    return Scaffold(
      key: const Key('screen-study'),
      backgroundColor: Colors.transparent,
      body: AurixBackground(
        child: SafeArea(
          bottom: false,
          child: ListView(
            key: const Key('study-list'),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              Text('Study', style: textTheme.headlineSmall),
              const SizedBox(height: AurixSpacing.lg),
              AurixCard(
                key: const Key('study-focus'),
                onTap: () => _open(const FocusScreen()),
                child: Row(
                  children: [
                    const Icon(Icons.timer_outlined, color: AurixColors.cyan),
                    const SizedBox(width: AurixSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Focus timer', style: textTheme.titleSmall),
                          Text(
                            focus.running
                                ? (focus.phase == FocusPhase.rest
                                    ? 'On a break, ${mmss(focus.left(now))} left'
                                    : 'Focusing, ${mmss(focus.left(now))} left')
                                : '${focus.focusMinutes} min focus, '
                                    '${focus.restMinutes} min break · '
                                    '${focus.sessionsToday} today',
                            style: textTheme.bodySmall?.copyWith(
                              color: AurixColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              key: const Key('study-goal-bar'),
                              value: (focus.minutesToday / goal).clamp(0, 1),
                              minHeight: 6,
                              backgroundColor: AurixColors.surfaceHigh,
                              color: focus.minutesToday >= goal
                                  ? AurixColors.success
                                  : AurixColors.cyan,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${focus.minutesToday} of $goal min today'
                            '${streak > 0 ? ' · 🔥 $streak-day streak' : ''}',
                            key: const Key('study-goal'),
                            style: textTheme.bodySmall?.copyWith(
                              color: AurixColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right,
                        color: AurixColors.textSecondary),
                  ],
                ),
              ),
              const SizedBox(height: AurixSpacing.xl),
              const TodayPlanCard(),
              const SizedBox(height: AurixSpacing.xl),
              const HomeworkSection(),
              const SizedBox(height: AurixSpacing.xl),
              const ExamsSection(),
              const SizedBox(height: AurixSpacing.xl),
              const SyllabusSection(),
              const SizedBox(height: AurixSpacing.xl),
              const MarksSection(),
              const SizedBox(height: AurixSpacing.xl),
              const TimetableSection(),
              const SizedBox(height: AurixSpacing.xl),
              Row(
                children: [
                  Expanded(
                    child: Text('Flashcards', style: textTheme.titleMedium),
                  ),
                  TextButton.icon(
                    key: const Key('study-new-deck'),
                    onPressed: _newDeck,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('New deck'),
                  ),
                ],
              ),
              if (cards.decks.isEmpty)
                Text(
                  'Make a deck for a chapter, like "Geography: Soils", and '
                  'add cards by hand, from notes, or with AI.',
                  key: const Key('study-no-decks'),
                  style: textTheme.bodySmall?.copyWith(
                    color: AurixColors.textSecondary,
                  ),
                ),
              for (final d in cards.decks)
                Card(
                  key: Key('deck-${d.id}'),
                  color: AurixColors.surface,
                  margin: const EdgeInsets.only(bottom: AurixSpacing.sm),
                  child: ListTile(
                    leading: const Icon(Icons.style_outlined,
                        color: AurixColors.purple),
                    title: Text(d.name),
                    subtitle: Builder(
                      builder: (_) {
                        final inDeck = cards.inDeck(d.id);
                        final due = inDeck.where((c) => isDue(c, now)).length;
                        return Text(
                          '${inDeck.length} cards'
                          '${due > 0 ? ' · $due to review' : ''}',
                        );
                      },
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _open(DeckScreen(deckId: d.id)),
                  ),
                ),
              const SizedBox(height: AurixSpacing.xl),
              Text('Quiz me', style: textTheme.titleMedium),
              const SizedBox(height: AurixSpacing.sm),
              TextField(
                key: const Key('quiz-topic'),
                controller: _topic,
                textInputAction: TextInputAction.go,
                onSubmitted: (_) => _quiz(),
                decoration: const InputDecoration(
                  hintText: 'Topic, like "ICSE Physics: refraction"',
                ),
              ),
              const SizedBox(height: AurixSpacing.sm),
              Wrap(
                spacing: AurixSpacing.sm,
                runSpacing: AurixSpacing.xs,
                children: [
                  for (final n in const [5, 10])
                    ChoiceChip(
                      key: Key('quiz-count-$n'),
                      label: Text('$n questions'),
                      selected: _count == n,
                      onSelected: (_) => setState(() => _count = n),
                    ),
                  for (final l in const ['easy', 'medium', 'hard'])
                    ChoiceChip(
                      key: Key('quiz-level-$l'),
                      label: Text(l[0].toUpperCase() + l.substring(1)),
                      selected: _level == l,
                      onSelected: (_) => setState(() => _level = l),
                    ),
                ],
              ),
              const SizedBox(height: AurixSpacing.md),
              AurixButton(
                key: const Key('quiz-start'),
                label: _making ? 'Making your quiz…' : 'Start quiz',
                icon: Icons.quiz_outlined,
                loading: _making,
                expand: true,
                onPressed: _making ? null : _quiz,
              ),
              const SizedBox(height: AurixSpacing.sm),
              Text(
                'AI quizzes need a Gemini or Groq key. Deck quizzes work '
                'offline.',
                style: textTheme.bodySmall?.copyWith(
                  color: AurixColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog();

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('New deck'),
        content: TextField(
          key: const Key('deck-name'),
          controller: _name,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Chapter or topic, like "Biology: Cell"',
          ),
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('deck-name-save'),
            onPressed: () => Navigator.pop(context, _name.text),
            child: const Text('Create'),
          ),
        ],
      );
}
