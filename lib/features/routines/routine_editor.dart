import 'package:flutter/material.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/research/news.dart';
import '../../core/routines/routines.dart';
import '../../core/widgets/aurix_background.dart';

/// Makes or changes a routine. Returns the routine (not yet saved).
class RoutineEditor extends StatefulWidget {
  const RoutineEditor({super.key, this.routine, this.template});

  final Routine? routine;
  final (String, List<RoutineStep>, int?)? template;

  @override
  State<RoutineEditor> createState() => _RoutineEditorState();
}

class _RoutineEditorState extends State<RoutineEditor> {
  late final TextEditingController _name;
  late List<RoutineStep> _steps;
  TimeOfDay? _time;
  bool _weekdays = false;
  bool _speak = false;

  @override
  void initState() {
    super.initState();
    final r = widget.routine;
    final t = widget.template;
    _name = TextEditingController(text: r?.name ?? t?.$1 ?? '');
    _steps = [...?r?.steps, if (r == null) ...?t?.$2];
    final at = r != null ? r.at : t?.$3;
    _time = at == null ? null : TimeOfDay(hour: at ~/ 60, minute: at % 60);
    _weekdays = r?.weekdaysOnly ?? false;
    _speak = r?.speak ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _valid => _name.text.trim().isNotEmpty && _steps.isNotEmpty;

  void _save() {
    final at = _time == null ? null : _time!.hour * 60 + _time!.minute;
    final base = widget.routine ??
        Routine(id: '', name: _name.text.trim(), steps: const []);
    Navigator.pop(
      context,
      base.copyWith(
        name: _name.text.trim(),
        steps: _steps,
        at: at,
        clearAt: at == null,
        weekdaysOnly: _weekdays,
        speak: _speak,
      ),
    );
  }

  Future<void> _addStep() async {
    final step = await showDialog<RoutineStep>(
      context: context,
      builder: (_) => const _StepDialog(),
    );
    if (step != null) setState(() => _steps = [..._steps, step]);
  }

  void _move(int i, int by) {
    final j = i + by;
    if (j < 0 || j >= _steps.length) return;
    setState(() {
      final list = [..._steps];
      final s = list.removeAt(i);
      list.insert(j, s);
      _steps = list;
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final secondary =
        textTheme.bodySmall?.copyWith(color: AurixColors.textSecondary);
    return Scaffold(
      key: const Key('screen-routine-editor'),
      appBar: AppBar(
        backgroundColor: AurixColors.background,
        surfaceTintColor: Colors.transparent,
        title: Text(widget.routine == null ? 'New routine' : 'Edit routine'),
        actions: [
          TextButton(
            key: const Key('routine-save'),
            onPressed: _valid ? _save : null,
            child: const Text('Save'),
          ),
        ],
      ),
      body: AurixBackground(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              key: const Key('routine-name'),
              controller: _name,
              maxLength: 40,
              decoration: const InputDecoration(labelText: 'Name'),
              onChanged: (_) => setState(() {}),
            ),
            Material(
              type: MaterialType.transparency,
              child: ListTile(
                key: const Key('routine-time'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.alarm),
                title: Text(_time == null
                    ? 'Remind me: only when I ask'
                    : 'Remind me at ${_time!.format(context)}'),
                subtitle: Text('A notification you tap to start it',
                    style: secondary),
                trailing: _time == null
                    ? null
                    : IconButton(
                        key: const Key('routine-time-clear'),
                        tooltip: 'No reminder',
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() => _time = null),
                      ),
                onTap: () async {
                  final t = await showTimePicker(
                    context: context,
                    initialTime: _time ?? const TimeOfDay(hour: 7, minute: 0),
                  );
                  if (t != null) setState(() => _time = t);
                },
              ),
            ),
            if (_time != null)
              Material(
                type: MaterialType.transparency,
                child: SwitchListTile(
                  key: const Key('routine-weekdays'),
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: AurixColors.cyan,
                  title: const Text('Only Monday to Friday'),
                  value: _weekdays,
                  onChanged: (v) => setState(() => _weekdays = v),
                ),
              ),
            Material(
              type: MaterialType.transparency,
              child: SwitchListTile(
                key: const Key('routine-speak'),
                contentPadding: EdgeInsets.zero,
                activeThumbColor: AurixColors.cyan,
                title: const Text('Read it aloud'),
                subtitle:
                    Text('AURIX speaks each step as it runs', style: secondary),
                value: _speak,
                onChanged: (v) => setState(() => _speak = v),
              ),
            ),
            const SizedBox(height: AurixSpacing.md),
            Text('Steps', style: textTheme.titleSmall),
            for (var i = 0; i < _steps.length; i++)
              Card(
                key: Key('routine-step-$i'),
                color: AurixColors.surface,
                margin: const EdgeInsets.only(top: AurixSpacing.sm),
                child: Material(
                  type: MaterialType.transparency,
                  child: ListTile(
                    leading: Icon(_steps[i].kind.icon, color: AurixColors.cyan),
                    title: Text(_steps[i].summary,
                        maxLines: 2, overflow: TextOverflow.ellipsis),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Move up',
                          icon: const Icon(Icons.arrow_upward, size: 18),
                          onPressed: i == 0 ? null : () => _move(i, -1),
                        ),
                        IconButton(
                          key: Key('routine-step-remove-$i'),
                          tooltip: 'Remove',
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () =>
                              setState(() => _steps = [..._steps]..removeAt(i)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: AurixSpacing.md),
            if (_steps.length < maxSteps)
              OutlinedButton.icon(
                key: const Key('routine-add-step'),
                onPressed: _addStep,
                icon: const Icon(Icons.add),
                label: const Text('Add a step'),
              ),
            const SizedBox(height: AurixSpacing.sm),
            Text(
              'Routines only work inside AURIX. They never send messages, '
              'call, pay, share or delete anything.',
              style: secondary,
            ),
          ],
        ),
      ),
    );
  }
}

class _StepDialog extends StatefulWidget {
  const _StepDialog();

  @override
  State<_StepDialog> createState() => _StepDialogState();
}

class _StepDialogState extends State<_StepDialog> {
  StepKind _kind = StepKind.say;
  final _text = TextEditingController();
  String _choice = 'india';

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  RoutineStep? get _step => switch (_kind) {
        StepKind.say || StepKind.addTask => _text.text.trim().isEmpty
            ? null
            : RoutineStep(_kind, _text.text.trim()),
        StepKind.news || StepKind.open => RoutineStep(_kind, _choice),
        _ => RoutineStep(_kind),
      };

  @override
  Widget build(BuildContext context) {
    final choices = switch (_kind) {
      StepKind.news => {
          for (final t in NewsTopic.values) t.name: t.label,
        },
      StepKind.open => {
          for (final e in routineScreens.entries) e.key: e.value.$1,
        },
      _ => const <String, String>{},
    };
    return AlertDialog(
      title: const Text('Add a step'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownButton<StepKind>(
              key: const Key('step-kind'),
              isExpanded: true,
              value: _kind,
              items: [
                for (final k in StepKind.values)
                  DropdownMenuItem(value: k, child: Text(k.label)),
              ],
              onChanged: (k) => setState(() {
                _kind = k ?? StepKind.say;
                _choice = _kind == StepKind.open ? 'planner' : 'india';
              }),
            ),
            if (_kind.textLabel != null)
              TextField(
                key: const Key('step-text'),
                controller: _text,
                maxLength: 200,
                decoration: InputDecoration(labelText: _kind.textLabel),
                onChanged: (_) => setState(() {}),
              ),
            if (choices.isNotEmpty)
              DropdownButton<String>(
                key: const Key('step-choice'),
                isExpanded: true,
                value: _choice,
                items: [
                  for (final e in choices.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) => setState(() => _choice = v ?? _choice),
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
          key: const Key('step-add'),
          onPressed: _step == null ? null : () => Navigator.pop(context, _step),
          child: const Text('Add'),
        ),
      ],
    );
  }
}
