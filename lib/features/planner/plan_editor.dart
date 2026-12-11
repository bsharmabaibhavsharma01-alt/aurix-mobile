import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/planner/planner.dart';
import '../../core/planner/reminders.dart';
import '../../core/widgets/aurix_button.dart';
import 'plan_format.dart';

/// Opens the add or edit sheet. Returns the saved item, or null.
Future<PlanItem?> showPlanEditor(
  BuildContext context, {
  PlanItem? item,
  PlanKind kind = PlanKind.task,
  DateTime? day,
}) =>
    showModalBottomSheet<PlanItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AurixColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => PlanEditor(item: item, kind: kind, day: day),
    );

class PlanEditor extends ConsumerStatefulWidget {
  const PlanEditor({super.key, this.item, this.kind = PlanKind.task, this.day});

  final PlanItem? item;
  final PlanKind kind;
  final DateTime? day;

  @override
  ConsumerState<PlanEditor> createState() => _PlanEditorState();
}

class _PlanEditorState extends ConsumerState<PlanEditor> {
  late final _title = TextEditingController(text: widget.item?.title ?? '');
  late final _notes = TextEditingController(text: widget.item?.notes ?? '');
  late PlanKind _kind = widget.item?.kind ?? widget.kind;
  late DateTime? _date = widget.item?.due ?? widget.day;
  late TimeOfDay? _time = widget.item != null && widget.item!.hasTime
      ? TimeOfDay.fromDateTime(widget.item!.due!)
      : null;
  late RepeatRule _repeat = widget.item?.repeat ?? RepeatRule.none;
  late bool _important = widget.item?.important ?? false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = ref.read(plannerClockProvider)();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 9, minute: 0),
    );
    if (picked != null) setState(() => _time = picked);
  }

  void _save() {
    var title = _title.text.trim();
    if (title.isEmpty && _kind == PlanKind.alarm) title = 'Alarm';
    if (title.isEmpty) {
      setState(() => _error = 'Write what it is about.');
      return;
    }
    final now = ref.read(plannerClockProvider)();
    var date = _date;
    final time = _time;
    if (_kind != PlanKind.task && time == null) {
      setState(
          () => _error = 'Pick a time for the ${_kind.label.toLowerCase()}.');
      return;
    }
    if (date == null && time != null) {
      date = DateTime(now.year, now.month, now.day);
    }
    final due = date == null
        ? null
        : DateTime(date.year, date.month, date.day, time?.hour ?? 0,
            time?.minute ?? 0);
    final repeat = time == null ? RepeatRule.none : _repeat;
    final controller = ref.read(plannerProvider.notifier);
    final old = widget.item;
    final item = old == null
        ? controller.draft(
            title,
            kind: _kind,
            due: due,
            hasTime: time != null,
            repeat: repeat,
            notes: _notes.text,
            important: _important,
          )
        : old.copyWith(
            title: title,
            notes: _notes.text.trim(),
            kind: _kind,
            due: due,
            clearDue: due == null,
            hasTime: time != null,
            repeat: repeat,
            important: _important,
          );
    Navigator.of(context).pop(item);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final now = ref.watch(plannerClockProvider)();
    final preview = _date == null && _time == null
        ? 'No date'
        : whenText(
            PlanItem(
              id: '',
              title: '',
              createdAt: now,
              due: () {
                final d = _date ?? now;
                return DateTime(d.year, d.month, d.day, _time?.hour ?? 0,
                    _time?.minute ?? 0);
              }(),
              hasTime: _time != null,
              repeat: _time == null ? RepeatRule.none : _repeat,
            ),
            now,
          );
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AurixSpacing.xl,
        AurixSpacing.lg,
        AurixSpacing.xl,
        MediaQuery.viewInsetsOf(context).bottom + AurixSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          key: const Key('plan-editor'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.item == null ? 'New' : 'Edit',
              style: textTheme.titleLarge,
            ),
            const SizedBox(height: AurixSpacing.md),
            Wrap(
              spacing: AurixSpacing.sm,
              children: [
                for (final k in PlanKind.values)
                  ChoiceChip(
                    key: Key('plan-kind-${k.name}'),
                    label: Text(k.label),
                    selected: _kind == k,
                    selectedColor: AurixColors.purple.withValues(alpha: 0.4),
                    onSelected: (_) => setState(() => _kind = k),
                  ),
              ],
            ),
            const SizedBox(height: AurixSpacing.md),
            TextField(
              key: const Key('plan-title'),
              controller: _title,
              autofocus: widget.item == null,
              textCapitalization: TextCapitalization.sentences,
              maxLength: 120,
              decoration: InputDecoration(
                hintText: switch (_kind) {
                  PlanKind.task => 'What do you need to do?',
                  PlanKind.reminder => 'What should I remind you about?',
                  PlanKind.alarm => 'Alarm name (optional)',
                },
                counterText: '',
              ),
            ),
            TextField(
              key: const Key('plan-notes'),
              controller: _notes,
              maxLines: 2,
              decoration: const InputDecoration(hintText: 'Notes (optional)'),
            ),
            const SizedBox(height: AurixSpacing.md),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('plan-date'),
                    onPressed: _pickDate,
                    icon: const Icon(Icons.event_outlined, size: 18),
                    label: Text(
                      _date == null
                          ? 'Date'
                          : '${_date!.day}/${_date!.month}/${_date!.year}',
                    ),
                  ),
                ),
                const SizedBox(width: AurixSpacing.sm),
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('plan-time'),
                    onPressed: _pickTime,
                    icon: const Icon(Icons.schedule, size: 18),
                    label:
                        Text(_time == null ? 'Time' : _time!.format(context)),
                  ),
                ),
                if (_date != null || _time != null)
                  IconButton(
                    key: const Key('plan-clear-when'),
                    tooltip: 'No date',
                    onPressed: () => setState(() {
                      _date = null;
                      _time = null;
                    }),
                    icon: const Icon(Icons.close, size: 18),
                  ),
              ],
            ),
            if (_time != null) ...[
              const SizedBox(height: AurixSpacing.sm),
              Wrap(
                spacing: AurixSpacing.sm,
                children: [
                  for (final r in RepeatRule.values)
                    ChoiceChip(
                      key: Key('plan-repeat-${r.name}'),
                      label: Text(r.label),
                      selected: _repeat == r,
                      onSelected: (_) => setState(() => _repeat = r),
                    ),
                ],
              ),
            ],
            const SizedBox(height: AurixSpacing.sm),
            Text(
              preview,
              key: const Key('plan-when-preview'),
              style: textTheme.bodySmall?.copyWith(
                color: AurixColors.textSecondary,
              ),
            ),
            Material(
              type: MaterialType.transparency,
              child: SwitchListTile(
                key: const Key('plan-important'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Important'),
                value: _important,
                onChanged: (v) => setState(() => _important = v),
              ),
            ),
            if (_error != null)
              Text(
                _error!,
                key: const Key('plan-error'),
                style: textTheme.bodySmall?.copyWith(
                  color: AurixColors.warning,
                ),
              ),
            const SizedBox(height: AurixSpacing.md),
            AurixButton(
              key: const Key('plan-save'),
              label: 'Save',
              icon: Icons.check,
              expand: true,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
