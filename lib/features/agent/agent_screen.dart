import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/agent/agent.dart';
import '../../core/ai/ai_gateway.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/planner/planner.dart';
import '../../core/safety/safety.dart';
import '../../core/study/ai_study.dart';
import '../../core/widgets/aurix_background.dart';
import '../../core/widgets/aurix_button.dart';
import '../chat/widgets/markdown_lite.dart';
import '../planner/plan_format.dart';

const _examples = [
  'Plan my ICSE preboard revision for the next 2 weeks',
  'Help me wake up early and exercise every day',
  'Get ready for my science project due Friday',
];

/// The AI task agent: a goal becomes a list of steps; the user picks which
/// to run, and AURIX does them inside the app.
class AgentScreen extends ConsumerStatefulWidget {
  const AgentScreen({super.key});

  @override
  ConsumerState<AgentScreen> createState() => _AgentScreenState();
}

class _AgentScreenState extends ConsumerState<AgentScreen> {
  final _goal = TextEditingController();
  bool _planning = false;
  bool _running = false;
  AgentPlan? _plan;
  final Set<int> _picked = {};
  final Map<int, StepResult> _results = {};
  String? _error;

  @override
  void dispose() {
    _goal.dispose();
    super.dispose();
  }

  Future<void> _makePlan() async {
    final goal = _goal.text.trim();
    if (goal.isEmpty || _planning) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _planning = true;
      _error = null;
      _plan = null;
      _results.clear();
    });
    try {
      final plan = await makeAgentPlan(
        ref.read(aiGatewayProvider),
        goal,
        ref.read(agentClockProvider)(),
      );
      if (!mounted) return;
      setState(() {
        _plan = plan;
        _picked
          ..clear()
          ..addAll(List.generate(plan.steps.length, (i) => i));
      });
    } on StudyAiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Planning failed. Try again.');
    } finally {
      if (mounted) setState(() => _planning = false);
    }
  }

  Future<void> _run() async {
    final plan = _plan;
    if (plan == null || _running) return;
    if (ref.read(safetyProvider).emergencyStop) {
      setState(() => _error = 'Emergency stop is on, so the agent will not '
          'act. Turn it off in Settings → Safety.');
      return;
    }
    setState(() => _running = true);
    final runner = ref.read(agentRunnerProvider);
    for (final i in _picked.toList()..sort()) {
      if (!mounted || ref.read(safetyProvider).emergencyStop) break;
      if (_results.containsKey(i)) continue;
      final result = await runner.run(plan.steps[i]);
      if (mounted) setState(() => _results[i] = result);
    }
    if (mounted) setState(() => _running = false);
  }

  IconData _icon(AgentAction a) => switch (a) {
        AgentAction.task => Icons.check_circle_outline,
        AgentAction.reminder => Icons.notifications_active_outlined,
        AgentAction.alarm => Icons.alarm,
        AgentAction.remember => Icons.psychology_outlined,
        AgentAction.flashcards => Icons.style_outlined,
        AgentAction.research => Icons.travel_explore,
        AgentAction.note => Icons.lightbulb_outline,
      };

  String _when(AgentStep s) {
    final w = s.when;
    if (w == null) return '';
    final now = ref.read(agentClockProvider)();
    return whenText(
      PlanItem(
        id: '',
        title: '',
        createdAt: now,
        due: w,
        hasTime: s.hasTime,
        repeat: s.repeat,
      ),
      now,
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final plan = _plan;
    final done =
        plan != null && _results.length == _picked.length && _picked.isNotEmpty;
    return Scaffold(
      key: const Key('screen-agent'),
      appBar: AppBar(
        backgroundColor: AurixColors.background,
        surfaceTintColor: Colors.transparent,
        title: const Text('AI task agent'),
      ),
      body: AurixBackground(
        child: ListView(
          padding: const EdgeInsets.all(AurixSpacing.lg),
          children: [
            Text(
              'Tell AURIX a goal. It plans the steps; you choose which to '
              'run. The agent only works inside AURIX: it never sends, '
              'calls, pays or deletes anything.',
              style: textTheme.bodySmall?.copyWith(
                color: AurixColors.textSecondary,
              ),
            ),
            const SizedBox(height: AurixSpacing.md),
            TextField(
              key: const Key('agent-goal'),
              controller: _goal,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(hintText: 'Your goal'),
            ),
            const SizedBox(height: AurixSpacing.sm),
            Wrap(
              spacing: AurixSpacing.sm,
              runSpacing: AurixSpacing.xs,
              children: [
                for (final (i, e) in _examples.indexed)
                  ActionChip(
                    key: Key('agent-example-$i'),
                    label: Text(e, style: textTheme.bodySmall),
                    onPressed: () => setState(() => _goal.text = e),
                  ),
              ],
            ),
            const SizedBox(height: AurixSpacing.md),
            AurixButton(
              key: const Key('agent-plan'),
              label: _planning ? 'Planning…' : 'Make a plan',
              icon: Icons.auto_awesome,
              loading: _planning,
              expand: true,
              onPressed: _planning || _running ? null : _makePlan,
            ),
            if (_error != null) ...[
              const SizedBox(height: AurixSpacing.md),
              Text(
                _error!,
                key: const Key('agent-error'),
                style: textTheme.bodyMedium?.copyWith(
                  color: AurixColors.warning,
                ),
              ),
            ],
            if (plan != null) ...[
              const SizedBox(height: AurixSpacing.xl),
              if (plan.summary.isNotEmpty)
                Text(plan.summary, style: textTheme.titleSmall),
              const SizedBox(height: AurixSpacing.sm),
              for (final (i, s) in plan.steps.indexed)
                Card(
                  key: Key('agent-step-$i'),
                  color: AurixColors.surface,
                  margin: const EdgeInsets.only(bottom: AurixSpacing.sm),
                  child: CheckboxListTile(
                    value: _picked.contains(i),
                    onChanged: _running || _results.containsKey(i)
                        ? null
                        : (v) => setState(() {
                              v == true ? _picked.add(i) : _picked.remove(i);
                            }),
                    secondary: Icon(_icon(s.action), color: AurixColors.cyan),
                    title: Text(s.text),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          [s.action.label, _when(s)]
                              .where((t) => t.isNotEmpty)
                              .join(' · '),
                          style: textTheme.bodySmall?.copyWith(
                            color: AurixColors.textSecondary,
                          ),
                        ),
                        if (_results[i] case final r?)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: s.action == AgentAction.research && r.ok
                                ? MarkdownLite(r.message)
                                : Text(
                                    '${r.ok ? '✓' : '!'} ${r.message}',
                                    key: Key('agent-result-$i'),
                                    style: textTheme.bodySmall?.copyWith(
                                      color: r.ok
                                          ? AurixColors.success
                                          : AurixColors.warning,
                                    ),
                                  ),
                          ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: AurixSpacing.md),
              AurixButton(
                key: const Key('agent-run'),
                label: done
                    ? 'Done'
                    : (_running
                        ? 'Working…'
                        : 'Do ${_picked.length} selected steps'),
                icon: done ? Icons.check : Icons.play_arrow,
                loading: _running,
                expand: true,
                onPressed: done || _running || _picked.isEmpty ? null : _run,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
