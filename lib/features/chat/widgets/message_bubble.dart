import 'package:flutter/material.dart';

import '../../../app/theme/aurix_colors.dart';
import '../../../core/ai/ai_types.dart';
import '../../../core/design/aurix_tokens.dart';
import '../../../core/widgets/aurix_logo.dart';
import '../../home/greeting.dart';
import '../chat_message.dart';
import 'markdown_lite.dart';
import 'typing_dots.dart';

/// One chat bubble. The user's are on the right with the brand gradient;
/// AURIX's are on the left, dark with a thin cyan edge.
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    this.onLongPress,
    this.onRetry,
    this.onOpenSettings,
    this.onSpeak,
    this.speaking = false,
    this.onShare,
    this.cursorVisible = true,
  });

  final ChatMessage message;
  final VoidCallback? onLongPress;

  /// Shown under a failed or stopped answer.
  final VoidCallback? onRetry;

  /// Shown instead of Retry when the problem is a missing or wrong key.
  final VoidCallback? onOpenSettings;

  /// Read this answer aloud (or stop, when [speaking]).
  final VoidCallback? onSpeak;
  final bool speaking;

  /// Share this answer with another app.
  final VoidCallback? onShare;

  /// Blinking cursor state while streaming.
  final bool cursorVisible;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final maxWidth = MediaQuery.sizeOf(context).width * 0.82;
    final user = message.isUser;
    final bodyStyle = textTheme.bodyLarge!.copyWith(
      color: user ? Colors.white : AurixColors.textPrimary,
      fontSize: 15,
    );

    Widget content;
    if (user) {
      content = Text(message.text, style: bodyStyle);
    } else if (message.isStreaming && message.text.isEmpty) {
      content = const Padding(
        padding: EdgeInsets.symmetric(vertical: 6),
        child: TypingDots(),
      );
    } else {
      content = MarkdownLite(
        message.text,
        style: bodyStyle,
        trailing: message.isStreaming
            ? TextSpan(
                text: ' ▍',
                style: TextStyle(
                  color: cursorVisible ? AurixColors.cyan : Colors.transparent,
                ),
              )
            : null,
      );
    }

    final bubble = Container(
      constraints: BoxConstraints(maxWidth: maxWidth),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        gradient: user
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AurixColors.purple, Color(0xFF4B3BF5)],
              )
            : null,
        color: user ? null : AurixColors.surfaceHigh,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(18),
          topRight: const Radius.circular(18),
          bottomLeft: Radius.circular(user ? 18 : 4),
          bottomRight: Radius.circular(user ? 4 : 18),
        ),
        border: user
            ? null
            : Border.all(color: AurixColors.cyan.withValues(alpha: 0.25)),
        boxShadow:
            user ? AurixShadows.glow(AurixColors.purple, strength: 0.5) : null,
      ),
      child: content,
    );

    final meta = <String>[
      formatTime(message.createdAt),
      if (!user && message.engine != null && !message.isStreaming)
        message.engine!.label,
      if (message.state == MessageState.stopped) 'Stopped',
    ].join(' · ');

    final column = Column(
      crossAxisAlignment:
          user ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        GestureDetector(
          key: Key('bubble-${message.id}'),
          onLongPress: onLongPress,
          child: bubble,
        ),
        if (message.notice != null && !user)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              message.notice!,
              style: textTheme.labelSmall?.copyWith(color: AurixColors.warning),
            ),
          ),
        if (message.state == MessageState.failed)
          _ErrorLine(
            text: message.error ?? 'Could not answer.',
            onRetry: onRetry,
            onOpenSettings: message.errorKind == AiErrorKind.noKey ||
                    message.errorKind == AiErrorKind.badKey
                ? onOpenSettings
                : null,
          )
        else
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 4, right: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  meta,
                  style: textTheme.labelSmall?.copyWith(
                    color: AurixColors.textSecondary.withValues(alpha: 0.7),
                  ),
                ),
                if (!user &&
                    onSpeak != null &&
                    !message.isStreaming &&
                    message.text.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  InkWell(
                    key: Key('speak-${message.id}'),
                    customBorder: const CircleBorder(),
                    onTap: onSpeak,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        speaking
                            ? Icons.stop_circle_outlined
                            : Icons.volume_up_outlined,
                        size: 16,
                        color: speaking
                            ? AurixColors.cyan
                            : AurixColors.textSecondary,
                        semanticLabel: speaking ? 'Stop reading' : 'Read aloud',
                      ),
                    ),
                  ),
                ],
                if (!user &&
                    onShare != null &&
                    !message.isStreaming &&
                    message.text.isNotEmpty)
                  InkWell(
                    key: Key('share-${message.id}'),
                    customBorder: const CircleBorder(),
                    onTap: onShare,
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(
                        Icons.share_outlined,
                        size: 16,
                        color: AurixColors.textSecondary,
                        semanticLabel: 'Share',
                      ),
                    ),
                  ),
              ],
            ),
          ),
        if (message.state == MessageState.stopped && onRetry != null)
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, size: 16),
            label: const Text('Answer again'),
          ),
      ],
    );

    if (user) {
      return Align(alignment: Alignment.centerRight, child: column);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2, right: AurixSpacing.sm),
          child: AurixLogo(size: 28, glow: message.isStreaming ? 1 : 0.5),
        ),
        Flexible(child: column),
      ],
    );
  }
}

class _ErrorLine extends StatelessWidget {
  const _ErrorLine({required this.text, this.onRetry, this.onOpenSettings});

  final String text;
  final VoidCallback? onRetry;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
        decoration: BoxDecoration(
          color: AurixColors.danger.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AurixRadius.sm),
          border: Border.all(color: AurixColors.danger.withValues(alpha: 0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline,
                size: 16, color: AurixColors.danger),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                text,
                key: const Key('message-error'),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AurixColors.textPrimary,
                    ),
              ),
            ),
            if (onOpenSettings != null)
              TextButton(
                key: const Key('message-settings'),
                onPressed: onOpenSettings,
                child: const Text('Settings'),
              )
            else if (onRetry != null)
              TextButton(
                key: const Key('message-retry'),
                onPressed: onRetry,
                child: const Text('Retry'),
              ),
          ],
        ),
      ),
    );
  }
}
