import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/money/money.dart';
import '../../core/safety/safety.dart';
import '../../core/safety/safety_ui.dart';
import '../../core/widgets/aurix_background.dart';

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July',
  'August', 'September', 'October', 'November', 'December',
];

/// More → Money: what you spent and earned each month, by category, with
/// an optional monthly limit. Everything stays on the phone.
class MoneyScreen extends ConsumerStatefulWidget {
  const MoneyScreen({super.key});

  @override
  ConsumerState<MoneyScreen> createState() => _MoneyScreenState();
}

class _MoneyScreenState extends ConsumerState<MoneyScreen> {
  int _back = 0; // months before this one

  Future<void> _add() async {
    final r = await showDialog<(int, String, bool)>(
      context: context,
      builder: (_) => const _AddDialog(),
    );
    if (r == null) return;
    await ref
        .read(moneyProvider.notifier)
        .add(r.$1, note: r.$2, earned: r.$3);
  }

  Future<void> _budget() async {
    final current = ref.read(budgetProvider);
    final r = await showDialog<int>(
      context: context,
      builder: (_) => _BudgetDialog(current: current),
    );
    if (r != null) await ref.read(budgetProvider.notifier).set(r);
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(moneyProvider);
    final now = ref.watch(moneyClockProvider)();
    final month = DateTime(now.year, now.month - _back);
    final m = monthMoney(all, month);
    final budget = ref.watch(budgetProvider);
    final textTheme = Theme.of(context).textTheme;
    final secondary =
        textTheme.bodySmall?.copyWith(color: AurixColors.textSecondary);

    Widget figure(String key, String label, int paise, Color color) =>
        Expanded(
          child: Column(
            children: [
              Text(label, style: secondary),
              const SizedBox(height: 2),
              Text(rupees(paise),
                  key: Key(key),
                  style: textTheme.titleMedium?.copyWith(color: color)),
            ],
          ),
        );

    return Scaffold(
      key: const Key('screen-money'),
      appBar: AppBar(
        backgroundColor: AurixColors.background,
        surfaceTintColor: Colors.transparent,
        title: const Text('Money'),
        actions: [
          IconButton(
            key: const Key('money-budget'),
            tooltip: 'Monthly limit',
            icon: const Icon(Icons.savings_outlined),
            onPressed: _budget,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        key: const Key('money-add'),
        tooltip: 'Add',
        backgroundColor: AurixColors.purple,
        foregroundColor: Colors.white,
        onPressed: _add,
        child: const Icon(Icons.add),
      ),
      body: AurixBackground(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            Row(
              children: [
                IconButton(
                  key: const Key('money-prev'),
                  tooltip: 'Last month',
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => setState(() => _back++),
                ),
                Expanded(
                  child: Text(
                    '${_months[month.month - 1]} ${month.year}',
                    key: const Key('money-month'),
                    textAlign: TextAlign.center,
                    style: textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  key: const Key('money-next'),
                  tooltip: 'Next month',
                  icon: const Icon(Icons.chevron_right),
                  onPressed:
                      _back == 0 ? null : () => setState(() => _back--),
                ),
              ],
            ),
            Card(
              color: AurixColors.surface,
              child: Padding(
                padding: const EdgeInsets.all(AurixSpacing.md),
                child: Column(
                  children: [
                    Row(
                      children: [
                        figure('money-spent', 'Spent', m.spent,
                            AurixColors.warning),
                        figure('money-earned', 'Earned', m.earned,
                            AurixColors.cyan),
                        figure('money-left', 'Left', m.left,
                            m.left < 0 ? AurixColors.danger : AurixColors.textPrimary),
                      ],
                    ),
                    if (budget > 0 && _back == 0) ...[
                      const SizedBox(height: AurixSpacing.md),
                      LinearProgressIndicator(
                        value: (m.spent / budget).clamp(0, 1).toDouble(),
                        color: m.spent > budget
                            ? AurixColors.danger
                            : (m.spent >= budget * 0.8
                                ? AurixColors.warning
                                : AurixColors.cyan),
                        backgroundColor: AurixColors.surfaceHigh,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        m.spent > budget
                            ? 'Over your ${rupees(budget)} limit by ${rupees(m.spent - budget)}'
                            : '${rupees(budget - m.spent)} left of your ${rupees(budget)} limit',
                        key: const Key('money-budget-line'),
                        style: secondary,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (m.byCategory.isNotEmpty) ...[
              const SizedBox(height: AurixSpacing.md),
              Text('Where it went', style: textTheme.titleSmall),
              const SizedBox(height: AurixSpacing.sm),
              for (final e in m.byCategory.entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      SizedBox(
                          width: 80,
                          child: Text(e.key.label, style: textTheme.bodySmall)),
                      Expanded(
                        child: LinearProgressIndicator(
                          value: e.value / m.spent,
                          color: AurixColors.purple,
                          backgroundColor: AurixColors.surfaceHigh,
                        ),
                      ),
                      const SizedBox(width: AurixSpacing.sm),
                      Text(rupees(e.value), style: textTheme.bodySmall),
                    ],
                  ),
                ),
            ],
            const SizedBox(height: AurixSpacing.md),
            if (m.items.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: AurixSpacing.xl),
                child: Text(
                  'Nothing this month. Tap +, or tell AURIX "spent 120 on '
                  'lunch" or "1500 mile editing se".',
                  key: const Key('money-empty'),
                  textAlign: TextAlign.center,
                  style: secondary,
                ),
              ),
            for (final i in m.items)
              Card(
                key: Key('money-item-${i.id}'),
                color: AurixColors.surface,
                margin: const EdgeInsets.only(bottom: AurixSpacing.sm),
                child: Material(
                  type: MaterialType.transparency,
                  child: ListTile(
                    dense: true,
                    title: Text(i.note.isEmpty ? i.category.label : i.note),
                    subtitle: Text(
                      '${i.category.label} · ${i.at.day} ${_months[i.at.month - 1].substring(0, 3)}',
                      style: secondary,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${i.earned ? '+' : '−'}${rupees(i.paise)}',
                          style: textTheme.titleSmall?.copyWith(
                            color: i.earned
                                ? AurixColors.cyan
                                : AurixColors.textPrimary,
                          ),
                        ),
                        IconButton(
                          key: Key('money-delete-${i.id}'),
                          tooltip: 'Delete',
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () async {
                            final ok = await gateAction(
                              context,
                              ref,
                              ActionKind.deleteData,
                              title: 'Delete this entry?',
                              detail: '${i.note.isEmpty ? i.category.label : i.note}, ${rupees(i.paise)}',
                              confirmLabel: 'Delete',
                            );
                            if (ok) {
                              await ref
                                  .read(moneyProvider.notifier)
                                  .remove(i.id);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

int? _readPaise(String s) {
  final v = double.tryParse(s.replaceAll(',', '').trim());
  if (v == null || v < 0 || v > 10000000) return null;
  return (v * 100).round();
}

class _AddDialog extends StatefulWidget {
  const _AddDialog();

  @override
  State<_AddDialog> createState() => _AddDialogState();
}

class _AddDialogState extends State<_AddDialog> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  bool _earned = false;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final paise = _readPaise(_amount.text);
    return AlertDialog(
      title: const Text('Add money'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SegmentedButton<bool>(
            key: const Key('money-kind'),
            segments: const [
              ButtonSegment(value: false, label: Text('Spent')),
              ButtonSegment(value: true, label: Text('Earned')),
            ],
            selected: {_earned},
            onSelectionChanged: (s) => setState(() => _earned = s.first),
          ),
          TextField(
            key: const Key('money-amount'),
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
            ],
            decoration: const InputDecoration(labelText: 'Amount (₹)'),
            onChanged: (_) => setState(() {}),
          ),
          TextField(
            key: const Key('money-note'),
            controller: _note,
            maxLength: 80,
            decoration: const InputDecoration(labelText: 'What for'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          key: const Key('money-save'),
          onPressed: paise == null || paise == 0
              ? null
              : () => Navigator.pop(context, (paise, _note.text, _earned)),
          child: const Text('Add'),
        ),
      ],
    );
  }
}

class _BudgetDialog extends StatefulWidget {
  const _BudgetDialog({required this.current});

  final int current;

  @override
  State<_BudgetDialog> createState() => _BudgetDialogState();
}

class _BudgetDialogState extends State<_BudgetDialog> {
  late final TextEditingController _c = TextEditingController(
    text: widget.current == 0 ? '' : '${widget.current ~/ 100}',
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Monthly spending limit'),
      content: TextField(
        key: const Key('budget-amount'),
        controller: _c,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: const InputDecoration(
          labelText: 'Limit (₹), empty for none',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          key: const Key('budget-save'),
          onPressed: () =>
              Navigator.pop(context, _readPaise(_c.text.isEmpty ? '0' : _c.text) ?? 0),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
