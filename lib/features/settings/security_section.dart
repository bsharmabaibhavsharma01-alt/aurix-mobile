import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/docs/doc_text.dart';
import '../../core/phone/phone_actions.dart';
import '../../core/safety/safety.dart';
import '../../core/safety/safety_ui.dart';
import '../../core/security/app_lock.dart';
import '../../core/widgets/aurix_button.dart';
import '../../core/widgets/aurix_card.dart';
import '../../core/widgets/aurix_section_header.dart';
import 'my_data.dart';

/// Settings section: App lock, hide from recent apps, copy out or delete
/// everything AURIX keeps.
class SecuritySection extends ConsumerStatefulWidget {
  const SecuritySection({super.key});

  @override
  ConsumerState<SecuritySection> createState() => _SecuritySectionState();
}

class _SecuritySectionState extends ConsumerState<SecuritySection> {
  bool _busy = false;

  void _say(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _toggleLock(bool on) async {
    final result = await ref.read(appLockProvider.notifier).setEnabled(on);
    if (!mounted) return;
    switch (result) {
      case LockChange.done:
        _say(on ? 'App lock is on.' : 'App lock is off.');
      case LockChange.notConfirmed:
        _say('Not changed: the phone could not confirm it is you.');
      case LockChange.noScreenLock:
        _say('Set a screen lock (PIN, pattern or fingerprint) in your '
            'phone\'s settings first.');
    }
  }

  Future<void> _export() async {
    setState(() => _busy = true);
    try {
      final text = await ref.read(myDataProvider).export();
      if (!mounted) return;
      final now = DateTime.now();
      String two(int n) => n.toString().padLeft(2, '0');
      await shareFileSafely(
        context,
        ref,
        'aurix-backup-${now.year}-${two(now.month)}-${two(now.day)}.json',
        Uint8List.fromList(utf8.encode(text)),
        subject: 'My AURIX data',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    PickedFile? file;
    try {
      file = await ref.read(filePickerProvider).pick();
    } on DocReadException catch (e) {
      _say(e.message);
      return;
    }
    if (file == null || !mounted) return;
    final String text;
    final RestorePreview preview;
    try {
      text = utf8.decode(file.bytes);
      preview = MyData.preview(text);
    } on FormatException {
      _say('That file is not an AURIX data copy.');
      return;
    }
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restore this copy?'),
        content: Text('It has ${preview.summary}. AURIX adds what is not '
            'here yet and keeps everything you already have.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('restore-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final added = await ref.read(myDataProvider).restore(text);
      if (mounted) {
        _say(added == 0
            ? 'Nothing new: all of it was already here.'
            : 'Restored $added items.');
      }
    } on FormatException {
      if (mounted) _say('That file is not an AURIX data copy.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _wipe() async {
    final data = ref.read(myDataProvider);
    final counts = await data.counts();
    if (!mounted) return;
    final yes = await gateAction(
      context,
      ref,
      ActionKind.deleteData,
      title: 'Delete everything?',
      detail: 'This deletes ${counts.chats} chats, ${counts.memories} '
          'memories, ${counts.plans} tasks and reminders, ${counts.cards} '
          'study cards, ${counts.files} files, ${counts.habitsAndGoals} '
          'habits and goals, ${counts.money} money entries, your exams, '
          'timetable, marks and syllabus from this phone. It cannot be undone. Your AI '
          'keys and settings stay.',
      confirmLabel: 'Delete everything',
      danger: true,
    );
    if (!yes) return;
    setState(() => _busy = true);
    try {
      await data.wipe();
      if (mounted) _say('Everything is deleted.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lock = ref.watch(appLockProvider);
    final ctrl = ref.read(appLockProvider.notifier);
    final textTheme = Theme.of(context).textTheme;
    final secondary =
        textTheme.bodySmall?.copyWith(color: AurixColors.textSecondary);

    Widget toggle(String key, String title, String subtitle, bool value,
            ValueChanged<bool> onChanged) =>
        Material(
          type: MaterialType.transparency,
          child: SwitchListTile(
            key: Key(key),
            contentPadding: EdgeInsets.zero,
            activeThumbColor: AurixColors.cyan,
            title: Text(title, style: textTheme.titleSmall),
            subtitle: Text(subtitle, style: secondary),
            value: value,
            onChanged: onChanged,
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AurixSectionHeader(
          title: 'Lock and data',
          subtitle: 'Keep AURIX private, copy your data out or delete it.',
        ),
        const SizedBox(height: AurixSpacing.md),
        AurixCard(
          padding: const EdgeInsets.all(AurixSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              toggle(
                'lock-enabled',
                'App lock',
                'Ask for fingerprint, face or phone PIN to open AURIX',
                lock.enabled,
                _toggleLock,
              ),
              if (lock.enabled) ...[
                Text('Lock again', style: textTheme.titleSmall),
                const SizedBox(height: AurixSpacing.sm),
                Wrap(
                  spacing: AurixSpacing.sm,
                  children: [
                    for (final a in LockAfter.values)
                      ChoiceChip(
                        key: Key('lock-after-${a.name}'),
                        label: Text(a.label),
                        selected: lock.after == a,
                        selectedColor:
                            AurixColors.purple.withValues(alpha: 0.4),
                        onSelected: (_) => ctrl.setAfter(a),
                      ),
                  ],
                ),
                const SizedBox(height: AurixSpacing.sm),
              ],
              toggle(
                'lock-hide-recents',
                'Hide in recent apps',
                'Blocks screenshots and the preview in the app switcher '
                    '(Android)',
                lock.hideInRecents,
                ctrl.setHideInRecents,
              ),
              const Divider(height: AurixSpacing.xl),
              Wrap(
                spacing: AurixSpacing.sm,
                runSpacing: AurixSpacing.sm,
                children: [
                  AurixButton(
                    key: const Key('data-export'),
                    label: 'Copy out my data',
                    icon: Icons.ios_share,
                    variant: AurixButtonVariant.ghost,
                    onPressed: _busy ? null : _export,
                  ),
                  AurixButton(
                    key: const Key('data-restore'),
                    label: 'Restore from a copy',
                    icon: Icons.settings_backup_restore,
                    variant: AurixButtonVariant.ghost,
                    onPressed: _busy ? null : _restore,
                  ),
                  AurixButton(
                    key: const Key('data-wipe'),
                    label: 'Delete everything',
                    icon: Icons.delete_forever_outlined,
                    variant: AurixButtonVariant.ghost,
                    onPressed: _busy ? null : _wipe,
                  ),
                ],
              ),
              const SizedBox(height: AurixSpacing.sm),
              Text(
                'The copy is a file you save or send with any app you pick, '
                'and you can restore it later on this or a new phone. '
                'Your AI keys and files are never in it.',
                style: secondary,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
