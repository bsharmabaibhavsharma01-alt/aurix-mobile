import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/memory/memory.dart';
import '../../core/safety/safety.dart';
import '../../core/safety/safety_ui.dart';
import '../../core/widgets/aurix_background.dart';
import '../chat/chat_controller.dart';
import '../chat/conversations_screen.dart';

/// Everything AURIX remembers about the user: add, edit, delete, turn off.
class MemoryScreen extends ConsumerStatefulWidget {
  const MemoryScreen({super.key});

  @override
  ConsumerState<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends ConsumerState<MemoryScreen> {
  final _add = TextEditingController();

  @override
  void dispose() {
    _add.dispose();
    super.dispose();
  }

  void _toast(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _save() async {
    final text = _add.text;
    if (cleanMemory(text).isEmpty) return;
    final d = await ref.read(safetyProvider.notifier).check(
        ActionKind.rememberFacts,
        detail: cleanMemory(text),
        ask: (_, __) async => true);
    if (!passed(d)) {
      _toast('Remembering is blocked in Safety.');
      return;
    }
    final saved = await ref.read(memoriesProvider.notifier).add(text);
    if (!mounted) return;
    _add.clear();
    _toast(saved == null ? 'Already remembered.' : 'Remembered.');
  }

  Future<void> _edit(MemoryItem item) async {
    final changed = await showDialog<String>(
      context: context,
      builder: (context) => _EditMemoryDialog(text: item.text),
    );
    if (changed == null) return;
    await ref.read(memoriesProvider.notifier).edit(item.id, changed);
  }

  Future<void> _delete(MemoryItem item) async {
    final ok = await gateAction(
      context,
      ref,
      ActionKind.deleteData,
      title: 'Forget this memory?',
      detail: item.text,
      confirmLabel: 'Forget',
    );
    if (!ok) return;
    await ref.read(memoriesProvider.notifier).remove(item.id);
    if (mounted) _toast('Forgotten.');
  }

  Future<void> _deleteAll() async {
    final count = ref.read(memoriesProvider).length;
    final ok = await gateAction(
      context,
      ref,
      ActionKind.deleteData,
      title: 'Forget everything?',
      detail: 'AURIX will forget all $count memories. This cannot be undone.',
      confirmLabel: 'Forget all',
    );
    if (!ok) return;
    await ref.read(memoriesProvider.notifier).clear();
    if (mounted) _toast('All memories deleted.');
  }

  @override
  Widget build(BuildContext context) {
    final memories = ref.watch(memoriesProvider);
    final enabled = ref.watch(memoryEnabledProvider);
    final now = ref.watch(clockProvider)();
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      key: const Key('screen-memory'),
      appBar: AppBar(
        backgroundColor: AurixColors.background,
        surfaceTintColor: Colors.transparent,
        title: const Text('Memory'),
        actions: [
          if (memories.isNotEmpty)
            IconButton(
              key: const Key('memory-clear'),
              tooltip: 'Forget everything',
              onPressed: _deleteAll,
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
        ],
      ),
      body: AurixBackground(
        child: ListView(
          key: const Key('memory-list'),
          padding: const EdgeInsets.all(AurixSpacing.lg),
          children: [
            Material(
              type: MaterialType.transparency,
              child: SwitchListTile(
                key: const Key('memory-enabled'),
                contentPadding: EdgeInsets.zero,
                activeThumbColor: AurixColors.cyan,
                title: Text('Use memory', style: textTheme.titleSmall),
                subtitle: Text(
                  enabled
                      ? 'AURIX uses these facts in every answer. Saved only '
                          'on this phone, encrypted.'
                      : 'Off: AURIX does not use or save memories.',
                  style: textTheme.bodySmall?.copyWith(
                    color: AurixColors.textSecondary,
                  ),
                ),
                value: enabled,
                onChanged: ref.read(memoryEnabledProvider.notifier).set,
              ),
            ),
            const SizedBox(height: AurixSpacing.md),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('memory-add-field'),
                    controller: _add,
                    enabled: enabled,
                    maxLength: maxMemoryLength,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _save(),
                    decoration: const InputDecoration(
                      hintText: 'Add something to remember',
                      counterText: '',
                    ),
                  ),
                ),
                IconButton(
                  key: const Key('memory-add'),
                  tooltip: 'Remember',
                  onPressed: enabled ? _save : null,
                  icon: const Icon(Icons.add_circle_outline),
                  color: AurixColors.cyan,
                ),
              ],
            ),
            const SizedBox(height: AurixSpacing.sm),
            Text(
              'Tip: in Chat, say "remember that my exam is on 4 January" or '
              '"yaad rakho ki …". Say "forget …" or "… bhool jao" to remove one.',
              style: textTheme.bodySmall?.copyWith(
                color: AurixColors.textSecondary,
              ),
            ),
            const SizedBox(height: AurixSpacing.lg),
            if (memories.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 40),
                child: Text(
                  'Nothing remembered yet.',
                  key: const Key('memory-empty'),
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: AurixColors.textSecondary,
                  ),
                ),
              )
            else
              for (final m in memories)
                Card(
                  key: Key('memory-${m.id}'),
                  color: AurixColors.surface,
                  margin: const EdgeInsets.only(bottom: AurixSpacing.sm),
                  child: ListTile(
                    leading: Icon(
                      m.source == MemorySource.suggested
                          ? Icons.auto_awesome
                          : Icons.psychology_outlined,
                      color: AurixColors.purple,
                    ),
                    title: Text(m.text, style: textTheme.bodyMedium),
                    subtitle: Text(
                      '${m.source == MemorySource.suggested ? 'Suggested by AURIX · ' : ''}'
                      '${whenLabel(m.createdAt, now)}',
                      style: textTheme.bodySmall?.copyWith(
                        color: AurixColors.textSecondary,
                      ),
                    ),
                    onTap: () => _edit(m),
                    trailing: IconButton(
                      key: Key('memory-delete-${m.id}'),
                      tooltip: 'Forget',
                      onPressed: () => _delete(m),
                      icon: const Icon(Icons.close),
                      color: AurixColors.textSecondary,
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _EditMemoryDialog extends StatefulWidget {
  const _EditMemoryDialog({required this.text});

  final String text;

  @override
  State<_EditMemoryDialog> createState() => _EditMemoryDialogState();
}

class _EditMemoryDialogState extends State<_EditMemoryDialog> {
  late final _controller = TextEditingController(text: widget.text);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Edit memory'),
        content: TextField(
          key: const Key('memory-edit-field'),
          controller: _controller,
          autofocus: true,
          maxLines: 3,
          maxLength: maxMemoryLength,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('memory-edit-save'),
            onPressed: () => Navigator.pop(context, _controller.text),
            child: const Text('Save'),
          ),
        ],
      );
}
