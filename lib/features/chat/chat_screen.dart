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
import '../home/greeting.dart';
import '../../core/voice/voice.dart';
import '../voice/listening_sheet.dart';
import '../memory/memory_offer_card.dart';
import 'widgets/phone_offer_card.dart';
import '../../core/phone/phone_actions.dart';
import 'widgets/chat_input.dart';
import 'widgets/markdown_lite.dart';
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

  /// The answer being read aloud, if any.
  String? _speakingId;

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

  Future<void> _listen() async {
    ref.read(voiceOutputProvider).stop();
    final heard = await showListeningSheet(context);
    if (!mounted || heard == null || heard.isEmpty) return;
    if (ref.read(voiceSettingsProvider).autoSend) {
      _send(heard);
    } else {
      _input.text = heard;
      _input.selection = TextSelection.collapsed(offset: heard.length);
      _focus.requestFocus();
    }
  }

  Future<void> _speak(ChatMessage message) async {
    final out = ref.read(voiceOutputProvider);
    if (_speakingId == message.id) {
      await out.stop();
      if (mounted) setState(() => _speakingId = null);
      return;
    }
    setState(() => _speakingId = message.id);
    final voice = ref.read(voiceSettingsProvider);
    await out.speak(
      message.text,
      localeId: ref.read(voiceLocaleProvider),
      rate: voice.rate,
      pitch: voice.pitch,
    );
    if (mounted && _speakingId == message.id && !out.speaking.value) {
      setState(() => _speakingId = null);
    }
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

  void _newChat() {
    final chat = ref.read(chatProvider);
    if (chat.isEmpty) return;
    HapticFeedback.selectionClick();
    ref.read(chatProvider.notifier).newChat();
    _input.clear();
    _snack('New chat. The last one is saved in History.');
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
              leading:
                  const Icon(Icons.delete_outline, color: AurixColors.danger),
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
        await Clipboard.setData(
          ClipboardData(
            text: message.isUser ? message.text : plainText(message.text),
          ),
        );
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

    // Read finished answers aloud when the user asked for that.
    ref.listen(chatProvider, (previous, next) {
      final before = previous?.messages.lastOrNull;
      final after = next.messages.lastOrNull;
      if (before != null &&
          after != null &&
          before.id == after.id &&
          before.isStreaming &&
          after.state == MessageState.done &&
          !after.isUser &&
          ref.read(voiceSettingsProvider).readAloud &&
          !ref.read(voiceModeActiveProvider)) {
        _speak(after);
      }
    });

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
                              final older = index + 1 < messages.length
                                  ? messages[messages.length - 2 - index]
                                  : null;
                              final newDay = older == null ||
                                  !_sameDay(older.createdAt, message.createdAt);
                              return Padding(
                                padding: const EdgeInsets.only(top: 14),
                                child: Column(
                                  children: [
                                    if (newDay)
                                      _DaySeparator(
                                        label: dayLabel(
                                          message.createdAt,
                                          ref.read(clockProvider)(),
                                        ),
                                      ),
                                    AnimatedBuilder(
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
                                        onRetry:
                                            isLastAnswer && !chat.isReplying
                                                ? ref
                                                    .read(chatProvider.notifier)
                                                    .retry
                                                : null,
                                        onOpenSettings: () =>
                                            context.push(AurixRoutes.settings),
                                        onSpeak: () => _speak(message),
                                        onShare: () => shareSafely(
                                          context,
                                          ref,
                                          plainText(message.text),
                                        ),
                                        speaking: _speakingId == message.id,
                                      ),
                                    ),
                                  ],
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
              const MemoryOfferCard(),
              const PhoneOfferCard(),
              ChatInput(
                controller: _input,
                focusNode: _focus,
                replying: chat.isReplying,
                hint: chatHint(settings.language),
                onSend: _send,
                onStop: ref.read(chatProvider.notifier).stop,
                onMic: _listen,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// "Today", "Yesterday", or "Friday, 11 December".
String dayLabel(DateTime at, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(at.year, at.month, at.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  final label = formatLongDate(at);
  return at.year == now.year ? label : '$label ${at.year}';
}

class _DaySeparator extends StatelessWidget {
  const _DaySeparator({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          const Expanded(child: Divider(color: AurixColors.outline)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AurixColors.textSecondary,
                  ),
            ),
          ),
          const Expanded(child: Divider(color: AurixColors.outline)),
        ],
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
            key: const Key('chat-voice-mode'),
            tooltip: 'Talk hands-free',
            onPressed: () => context.push(AurixRoutes.voice),
            icon: const Icon(Icons.graphic_eq),
            color: AurixColors.purple,
          ),
          IconButton(
            key: const Key('chat-history'),
            tooltip: 'Chat history',
            onPressed: () => context.push(AurixRoutes.chats),
            icon: const Icon(Icons.history),
            color: AurixColors.textSecondary,
          ),
          IconButton(
            key: const Key('chat-new'),
            tooltip: 'New chat',
            onPressed: canClear ? onNewChat : null,
            icon: const Icon(Icons.add_comment_outlined),
            color: AurixColors.cyan,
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
