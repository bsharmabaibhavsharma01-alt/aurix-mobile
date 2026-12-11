import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/safety/safety.dart';
import '../../core/safety/safety_ui.dart';
import '../../core/widgets/aurix_background.dart';
import '../../core/widgets/aurix_icon_badge.dart';
import '../../core/widgets/aurix_text_field.dart';
import '../home/greeting.dart';
import 'chat_controller.dart';
import 'chat_repository.dart';

/// "Today 3:20 PM", "Yesterday", "10 Dec", "10 Dec 2025".
String whenLabel(DateTime at, DateTime now) {
  final day = DateTime(at.year, at.month, at.day);
  final today = DateTime(now.year, now.month, now.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return formatTime(at);
  if (diff == 1) return 'Yesterday';
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final base = '${at.day} ${months[at.month - 1]}';
  return at.year == now.year ? base : '$base ${at.year}';
}

/// Chat history: every saved conversation, searchable. Tap to open; long
/// press to pin, rename or delete.
class ConversationsScreen extends ConsumerStatefulWidget {
  const ConversationsScreen({super.key});

  @override
  ConsumerState<ConversationsScreen> createState() =>
      _ConversationsScreenState();
}

class _ConversationsScreenState extends ConsumerState<ConversationsScreen> {
  final _search = TextEditingController();
  String _query = '';
  List<ConversationSummary>? _results;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _runSearch(String q) async {
    setState(() => _query = q);
    if (q.trim().isEmpty) {
      setState(() => _results = null);
      return;
    }
    final found = await ref.read(chatRepositoryProvider).search(q);
    if (mounted && _query == q) setState(() => _results = found);
  }

  Future<void> _open(ConversationSummary c) async {
    await ref.read(chatProvider.notifier).open(c.id);
    if (!mounted) return;
    context.go(AurixRoutes.chat);
  }

  Future<void> _actions(ConversationSummary c) async {
    final repo = ref.read(chatRepositoryProvider);
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AurixColors.surfaceHigh,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const Key('history-pin'),
              leading:
                  Icon(c.pinned ? Icons.push_pin_outlined : Icons.push_pin),
              title: Text(c.pinned ? 'Unpin' : 'Pin to top'),
              onTap: () => Navigator.pop(context, 'pin'),
            ),
            ListTile(
              key: const Key('history-rename'),
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Rename'),
              onTap: () => Navigator.pop(context, 'rename'),
            ),
            ListTile(
              key: const Key('history-delete'),
              leading:
                  const Icon(Icons.delete_outline, color: AurixColors.danger),
              title: const Text('Delete chat'),
              onTap: () => Navigator.pop(context, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'pin':
        await repo.setPinned(c.id, !c.pinned);
      case 'rename':
        final name = await _askName(c.title);
        if (name != null && name.trim().isNotEmpty) {
          await repo.rename(c.id, name.trim());
        }
      case 'delete':
        final yes = await gateAction(
          context,
          ref,
          ActionKind.deleteData,
          title: 'Delete this chat?',
          detail: '"${c.title}" is deleted from this phone.',
          confirmLabel: 'Delete',
        );
        if (!yes) return;
        await repo.deleteConversation(c.id);
        ref.read(chatProvider.notifier).forget(c.id);
    }
    if (_query.isNotEmpty) await _runSearch(_query);
  }

  Future<String?> _askName(String current) {
    final controller = TextEditingController(text: current);
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AurixColors.surfaceHigh,
        title: const Text('Rename chat'),
        content: AurixTextField(
          key: const Key('history-rename-field'),
          controller: controller,
          maxLength: 60,
          autofocus: true,
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('history-rename-save'),
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final all = ref.watch(conversationsProvider);
    final now = ref.watch(clockProvider)();
    final current = ref.watch(chatProvider).conversationId;

    return Scaffold(
      key: const Key('screen-history'),
      appBar: AppBar(
        backgroundColor: AurixColors.background,
        surfaceTintColor: Colors.transparent,
        title: const Text('Chat history'),
      ),
      body: AurixBackground(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: AurixTextField(
                key: const Key('history-search'),
                controller: _search,
                hint: 'Search chats',
                icon: Icons.search,
                onChanged: _runSearch,
              ),
            ),
            Expanded(
              child: all.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Chat history could not be opened on this phone right '
                      'now. Chat still works, but chats are not being saved. '
                      'Restarting AURIX usually fixes this.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                data: (list) {
                  final shown = _results ?? list;
                  if (shown.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const AurixIconBadge(icon: Icons.history, size: 64),
                            const SizedBox(height: AurixSpacing.lg),
                            Text(
                              _query.isEmpty
                                  ? 'No saved chats yet.'
                                  : 'No chats match "$_query".',
                              key: const Key('history-empty'),
                              textAlign: TextAlign.center,
                              style: textTheme.bodyLarge?.copyWith(
                                color: AurixColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    key: const Key('history-list'),
                    padding: EdgeInsets.fromLTRB(
                      16,
                      4,
                      16,
                      24 + MediaQuery.paddingOf(context).bottom,
                    ),
                    itemCount: shown.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final c = shown[i];
                      final isOpen = c.id == current;
                      return Material(
                        color: AurixColors.surface.withValues(alpha: 0.9),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AurixRadius.md),
                          side: BorderSide(
                            color: isOpen
                                ? AurixColors.cyan.withValues(alpha: 0.7)
                                : AurixColors.outline,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          key: Key('history-item-${c.id}'),
                          onTap: () => _open(c),
                          onLongPress: () => _actions(c),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          leading: Icon(
                            c.pinned
                                ? Icons.push_pin
                                : Icons.chat_bubble_outline,
                            color: c.pinned
                                ? AurixColors.cyan
                                : AurixColors.textSecondary,
                          ),
                          title: Text(
                            c.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleSmall,
                          ),
                          subtitle: Text(
                            c.preview.isEmpty ? '…' : c.preview,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: AurixColors.textSecondary,
                            ),
                          ),
                          trailing: Text(
                            whenLabel(c.updatedAt, now),
                            style: textTheme.labelSmall?.copyWith(
                              color: AurixColors.textSecondary,
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
