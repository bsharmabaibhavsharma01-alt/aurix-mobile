import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/routines/routines.dart';
import '../../core/safety/safety.dart';
import '../../core/safety/safety_ui.dart';
import '../../core/widgets/aurix_background.dart';
import '../../core/widgets/aurix_button.dart';
import 'routine_editor.dart';

/// Routines: a few steps that run together (Morning, Study session,
/// Wind down…), by a tap, by saying their name in Chat, or from a daily
/// notification.
class RoutinesScreen extends ConsumerWidget {
  const RoutinesScreen({super.key});

  Future<void> _edit(BuildContext context, WidgetRef ref,
      [Routine? routine, (String, List<RoutineStep>, int?)? start]) async {
    final result = await Navigator.of(context).push<Routine>(
      MaterialPageRoute(
        builder: (_) => RoutineEditor(routine: routine, template: start),
      ),
    );
    if (result == null) return;
    final ctrl = ref.read(routinesProvider.notifier);
    if (routine == null) {
      await ctrl.add(
        result.name,
        result.steps,
        at: result.at,
        weekdaysOnly: result.weekdaysOnly,
        speak: result.speak,
      );
    } else {
      await ctrl.save(result);
    }
  }

  Future<void> _newRoutine(BuildContext context, WidgetRef ref) async {
    final templates = routineTemplates();
    final pick = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: AurixColors.surface,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < templates.length; i++)
              ListTile(
                key: Key('routine-template-$i'),
                leading: const Icon(Icons.auto_awesome_outlined),
                title: Text(templates[i].$1),
                subtitle: Text(
                  templates[i].$2.map((s) => s.kind.label).join(' → '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () => Navigator.pop(context, i),
              ),
            ListTile(
              key: const Key('routine-template-blank'),
              leading: const Icon(Icons.add),
              title: const Text('Start from scratch'),
              onTap: () => Navigator.pop(context, -1),
            ),
          ],
        ),
      ),
    );
    if (pick == null || !context.mounted) return;
    await _edit(context, ref, null, pick >= 0 ? templates[pick] : null);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routines = ref.watch(routinesProvider);
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      key: const Key('screen-routines'),
      appBar: AppBar(
        backgroundColor: AurixColors.background,
        surfaceTintColor: Colors.transparent,
        title: const Text('Routines'),
      ),
      floatingActionButton: FloatingActionButton(
        key: const Key('routines-add'),
        tooltip: 'New routine',
        backgroundColor: AurixColors.purple,
        foregroundColor: Colors.white,
        onPressed: () => _newRoutine(context, ref),
        child: const Icon(Icons.add),
      ),
      body: AurixBackground(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            Text(
              'A routine runs a few steps together. Tap Run, say "run my '
              'morning routine" in Chat, or let it remind you each day.',
              style: textTheme.bodySmall
                  ?.copyWith(color: AurixColors.textSecondary),
            ),
            const SizedBox(height: AurixSpacing.md),
            if (routines.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: AurixSpacing.xl),
                child: Text(
                  'No routines yet. Tap + to start from Morning, Study '
                  'session or Wind down.',
                  key: const Key('routines-empty'),
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium
                      ?.copyWith(color: AurixColors.textSecondary),
                ),
              ),
            for (final r in routines)
              Card(
                key: Key('routine-${r.id}'),
                color: AurixColors.surface,
                margin: const EdgeInsets.only(top: AurixSpacing.sm),
                child: Padding(
                  padding: const EdgeInsets.all(AurixSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () => _edit(context, ref, r),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(r.name, style: textTheme.titleSmall),
                                  Text(
                                    '${r.whenLabel} · ${r.steps.length} '
                                    'step${r.steps.length == 1 ? '' : 's'}',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: AurixColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          IconButton(
                            key: Key('routine-delete-${r.id}'),
                            tooltip: 'Delete',
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () async {
                              final ok = await gateAction(
                                context,
                                ref,
                                ActionKind.deleteData,
                                title: 'Delete "${r.name}"?',
                                detail: 'Its daily reminder stops too.',
                                confirmLabel: 'Delete',
                              );
                              if (ok) {
                                await ref
                                    .read(routinesProvider.notifier)
                                    .remove(r.id);
                              }
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: AurixSpacing.sm),
                      AurixButton(
                        key: Key('routine-run-${r.id}'),
                        label: 'Run',
                        icon: Icons.play_arrow,
                        onPressed: () => context.push('/routines/run/${r.id}'),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Runs one routine and shows each step's result as it comes.
class RoutineRunScreen extends ConsumerStatefulWidget {
  const RoutineRunScreen({super.key, required this.routineId});

  final String routineId;

  @override
  ConsumerState<RoutineRunScreen> createState() => _RoutineRunScreenState();
}

class _RoutineRunScreenState extends ConsumerState<RoutineRunScreen> {
  final List<StepResult> _results = [];
  bool _done = false;
  Routine? _routine;

  @override
  void initState() {
    super.initState();
    _routine = ref.read(routinesProvider.notifier).byId(widget.routineId);
    final r = _routine;
    if (r == null) {
      _done = true;
      return;
    }
    ref.read(routineRunnerProvider).run(r).listen(
      (res) {
        if (mounted) setState(() => _results.add(res));
      },
      onDone: () {
        if (mounted) setState(() => _done = true);
      },
    );
  }

  /// Tabs are switched to; other screens open on top.
  void _open(String route) {
    const tabs = {'/home', '/chat', '/planner', '/study', '/more'};
    if (tabs.contains(route)) {
      context.go(route);
    } else {
      context.push(route);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final r = _routine;
    return Scaffold(
      key: const Key('screen-routine-run'),
      appBar: AppBar(
        backgroundColor: AurixColors.background,
        surfaceTintColor: Colors.transparent,
        title: Text(r?.name ?? 'Routine'),
      ),
      body: AurixBackground(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (r == null)
              Text('This routine was deleted.',
                  key: const Key('routine-missing'),
                  style: textTheme.bodyMedium),
            for (var i = 0; i < _results.length; i++)
              Card(
                key: Key('routine-result-$i'),
                color: AurixColors.surface,
                margin: const EdgeInsets.only(bottom: AurixSpacing.sm),
                child: Padding(
                  padding: const EdgeInsets.all(AurixSpacing.md),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        _results[i].ok
                            ? _results[i].step.kind.icon
                            : Icons.error_outline,
                        color: _results[i].ok
                            ? AurixColors.cyan
                            : AurixColors.danger,
                      ),
                      const SizedBox(width: AurixSpacing.md),
                      Expanded(
                        child: _results[i].route != null
                            ? Align(
                                alignment: Alignment.centerLeft,
                                child: AurixButton(
                                  key: Key('routine-open-$i'),
                                  label: _results[i].lines.first,
                                  icon: Icons.open_in_new,
                                  variant: AurixButtonVariant.ghost,
                                  onPressed: () => _open(_results[i].route!),
                                ),
                              )
                            : Text(_results[i].lines.join('\n'),
                                style: textTheme.bodyMedium),
                      ),
                    ],
                  ),
                ),
              ),
            if (!_done)
              const Padding(
                padding: EdgeInsets.all(AurixSpacing.lg),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (r != null)
              Text('Routine finished.',
                  key: const Key('routine-finished'),
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall
                      ?.copyWith(color: AurixColors.textSecondary)),
          ],
        ),
      ),
    );
  }
}
