import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme/aurix_colors.dart';
import '../../core/ai/ai_status.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/widgets/aurix_background.dart';
import '../../core/widgets/aurix_logo.dart';
import 'chat_controller.dart';
import 'chat_message.dart';
import 'chat_suggestions.dart';
import 'widgets/chat_input.dart';
import 'widgets/message_bubble.dart';

/// Chat with AURIX: message bubbles, streamed answers, starter suggestions.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen>
    with SingleTickerProviderStateMixin {
  final _input = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  late final AnimationController _cursor = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );
  bool _showJump = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      final show = _scroll.hasClients && _scroll.offset > 240;
      if (show != _showJump) setState(() => _showJump = show);
    });
  }

  @override
  void dispose() {
    _cursor.dispose();
    _scroll.dispose();
    _focus.dispose();
    _input.dispose();
    super.dispose();
  }

  void _jumpToLatest() {
    if (!_scroll.hasClients) return;
    _scroll.animateTo(
      0,
      duration: AurixDurations.slow,
      curve: Curves.easeOutCubic,
    );
  }

  void _send(String text) {
    ref.read(chatProvider.notifier).send(text);
    _jumpToLatest();
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _newChat() async {
    final chat = ref.read(chatProvider);
    if (chat.isEmpty) return;
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AurixColors.surfaceHigh,
        title: const Text('Start a new chat?'),
        content: const Text('This conversation will be cleared.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('confirm-new-chat'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('New chat'),
          ),
        ],
      ),
    );
    if (yes == true) ref.read(chatProvider.notifier).clear();
  }

  Future<void> _showActions(ChatMessage message, bool isLastAnswer) async {
    HapticFeedback.mediumImpact();
    final controller = ref.read(chatProvider.notifier);
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AurixColors.surfaceHigh,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const Key('action-copy'),
              leading: const Icon(Icons.copy_rounded),
              title: const Text('Copy text'),
              onTap: () => Navigator.pop(context, 'copy'),
            ),
            if (isLastAnswer)
              ListTile(
                key: const Key('action-retry'),
                leading: const Icon(Icons.refresh),
                title: const Text('Answer again'),
                onTap: () => Navigator.pop(context, 'retry'),
              ),
            if (message.isUser)
              ListTile(
                key: const Key('action-edit'),
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Edit and send again'),
                onTap: () => Navigator.pop(context, 'edit'),
              ),
            ListTile(
              key: const Key('action-delete'),
              leading: const Icon(Icons.delete_outline, color: AurixColors.danger),
              title: const Text('Delete message'),
              onTap: () => Navigator.pop(context, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'copy':
        await Clipboard.setData(ClipboardData(text: message.text));
        _snack('Copied');
      case 'retry':
        controller.retry();
      case 'edit':
        _input.text = message.text;
        _input.selection = TextSelection.collapsed(offset: message.text.length);
        _focus.requestFocus();
      case 'delete':
        controller.delete(message.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(chatProvider);
    final settings = ref.watch(settingsProvider);
    final status = ref.watch(aiStatusProvider);
    final messages = chat.messages;

    if (chat.isReplying && !_cursor.isAnimating) {
      _cursor.repeat();
    } else if (!chat.isReplying && _cursor.isAnimating) {
      _cursor.stop();
    }

    return Scaffold(
      key: const Key('screen-chat'),
      // The tab shell already makes room for the keyboard.
      resizeToAvoidBottomInset: false,
      body: AurixBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _ChatHeader(
                status: status,
                canClear: messages.isNotEmpty,
                onNewChat: _newChat,
              ),
              Expanded(
                child: messages.isEmpty
                    ? _EmptyChat(
                        title: emptyChatTitle(
                          settings.language,
                          settings.firstName,
                        ),
                        suggestions: chatSuggestions[settings.language]!,
                        status: status,
                        onPick: _send,
                      )
                    : Stack(
                        children: [
                          ListView.builder(
                            key: const Key('chat-list'),
                            controller: _scroll,
                            reverse: true,
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                            itemCount: messages.length,
                            itemBuilder: (context, index) {
                              final message =
                                  messages[messages.length - 1 - index];
                              final isLast = index == 0;
                              final isLastAnswer = isLast && !message.isUser;
                              return Padding(
                                padding: const EdgeInsets.only(top: 14),
                                child: AnimatedBuilder(
                                  animation: _cursor,
                                  builder: (context, _) => MessageBubble(
                                    message: message,
                                    cursorVisible: _cursor.value < 0.5,
                                    onLongPress: message.isStreaming
                                        ? null
                                        : () => _showActions(
                                              message,
                                              isLastAnswer,
                                            ),
                                    onRetry: isLastAnswer && !chat.isReplying
                                        ? ref.read(chatProvider.notifier).retry
                                        : null,
                                    onOpenSettings: () =>
                                        context.push(AurixRoutes.settings),
                                  ),
                                ),
                              );
                            },
                          ),
                          Positioned(
                            right: 16,
                            bottom: 12,
                            child: AnimatedScale(
                              scale: _showJump ? 1 : 0,
                              duration: AurixDurations.normal,
                              child: FloatingActionButton.small(
                                key: const Key('chat-jump'),
                                heroTag: null,
                                backgroundColor: AurixColors.surfaceHigh,
                                foregroundColor: AurixColors.cyan,
                                onPressed: _jumpToLatest,
                                child: const Icon(Icons.keyboard_arrow_down),
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
              ChatInput(
                controller: _input,
                focusNode: _focus,
                replying: chat.isReplying,
                hint: chatHint(settings.language),
                onSend: _send,
                onStop: ref.read(chatProvider.notifier).stop,
                onMic: () => _snack('Voice chat arrives in Month 2.'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChatHeader extends StatelessWidget {
  const _ChatHeader({
    required this.status,
    required this.canClear,
    required this.onNewChat,
  });

  final AiStatus status;
  final bool canClear;
  final VoidCallback onNewChat;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AurixColors.outline)),
      ),
      child: Row(
        children: [
          const AurixLogo(size: 36, glow: 0.8),
          const SizedBox(width: AurixSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('AURIX', style: textTheme.titleMedium),
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: status.ready
                            ? AurixColors.success
                            : AurixColors.warning,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        status.label,
                        key: const Key('chat-status'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelSmall?.copyWith(
                          color: AurixColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            key: const Key('chat-new'),
            tooltip: 'New chat',
            onPressed: canClear ? onNewChat : null,
            icon: const Icon(Icons.add_comment_outlined),
            color: AurixColors.cyan,
          ),
          IconButton(
            key: const Key('chat-settings'),
            tooltip: 'AI settings',
            onPressed: () => context.push(AurixRoutes.settings),
            icon: const Icon(Icons.tune),
            color: AurixColors.textSecondary,
          ),
        ],
      ),
    );
  }
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat({
    required this.title,
    required this.suggestions,
    required this.status,
    required this.onPick,
  });

  final String title;
  final List<String> suggestions;
  final AiStatus status;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ListView(
      key: const Key('chat-empty'),
      padding: const EdgeInsets.fromLTRB(20, 32, 20, 20),
      children: [
        const Center(child: AurixLogo(size: 84, glow: 1)),
        const SizedBox(height: AurixSpacing.xl),
        Text(
          title,
          key: const Key('chat-empty-title'),
          textAlign: TextAlign.center,
          style: textTheme.headlineSmall,
        ),
        const SizedBox(height: AurixSpacing.sm),
        Text(
          status.hint,
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium?.copyWith(
            color: AurixColors.textSecondary,
          ),
        ),
        if (status.needsKey) ...[
          const SizedBox(height: AurixSpacing.md),
          Center(
            child: TextButton.icon(
              key: const Key('chat-add-key'),
              onPressed: () => context.push(AurixRoutes.settings),
              icon: const Icon(Icons.key_outlined),
              label: const Text('Add a free AI key'),
            ),
          ),
        ],
        const SizedBox(height: AurixSpacing.xxl),
        for (var i = 0; i < suggestions.length; i++) ...[
          _SuggestionChip(
            key: Key('suggestion-$i'),
            text: suggestions[i],
            onTap: () => onPick(suggestions[i]),
          ),
          const SizedBox(height: AurixSpacing.sm),
        ],
      ],
    );
  }
}

class _SuggestionChip extends StatelessWidget {
  const _SuggestionChip({super.key, required this.text, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AurixColors.surface.withValues(alpha: 0.9),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AurixRadius.md),
        side: BorderSide(color: AurixColors.purple.withValues(alpha: 0.5)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              const Icon(Icons.auto_awesome, size: 18, color: AurixColors.cyan),
              const SizedBox(width: AurixSpacing.md),
              Expanded(
                child: Text(
                  text,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              const Icon(
                Icons.north_east,
                size: 16,
                color: AurixColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
