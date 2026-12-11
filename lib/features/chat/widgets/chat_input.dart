import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme/aurix_colors.dart';
import '../../../app/theme/aurix_theme.dart';
import '../../../core/design/aurix_tokens.dart';
import '../chat_controller.dart';

/// The message box at the bottom of the chat, with the send button. While
/// AURIX is answering, the send button becomes a stop button.
class ChatInput extends StatefulWidget {
  const ChatInput({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.replying,
    required this.onSend,
    required this.onStop,
    required this.onMic,
    this.hint = 'Message AURIX…',
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool replying;
  final ValueChanged<String> onSend;
  final VoidCallback onStop;
  final VoidCallback onMic;
  final String hint;

  @override
  State<ChatInput> createState() => _ChatInputState();
}

class _ChatInputState extends State<ChatInput> {
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
    widget.focusNode.addListener(_onFocus);
    _hasText = widget.controller.text.trim().isNotEmpty;
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    widget.focusNode.removeListener(_onFocus);
    super.dispose();
  }

  void _onFocus() => setState(() {});

  void _onChanged() {
    final has = widget.controller.text.trim().isNotEmpty;
    if (has != _hasText) setState(() => _hasText = has);
  }

  void _send() {
    final text = widget.controller.text;
    if (text.trim().isEmpty) return;
    HapticFeedback.lightImpact();
    widget.onSend(text);
    widget.controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    final canSend = _hasText && !widget.replying;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: AurixColors.background.withValues(alpha: 0.92),
        border: const Border(top: BorderSide(color: AurixColors.outline)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: AurixColors.surfaceHigh,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: widget.focusNode.hasFocus
                      ? AurixColors.cyan.withValues(alpha: 0.7)
                      : AurixColors.outline,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('chat-input'),
                      controller: widget.controller,
                      focusNode: widget.focusNode,
                      minLines: 1,
                      maxLines: 5,
                      maxLength: maxMessageLength,
                      maxLengthEnforcement: MaxLengthEnforcement.enforced,
                      textCapitalization: TextCapitalization.sentences,
                      keyboardType: TextInputType.multiline,
                      cursorColor: AurixColors.cyan,
                      style: const TextStyle(
                        color: AurixColors.textPrimary,
                        fontSize: 15,
                        fontFamily: AurixTheme.bodyFont,
                        fontFamilyFallback: AurixTheme.fallbackFonts,
                      ),
                      decoration: InputDecoration(
                        hintText: widget.hint,
                        hintStyle: TextStyle(
                          color: AurixColors.textSecondary.withValues(
                            alpha: 0.7,
                          ),
                        ),
                        counterText: '',
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.fromLTRB(
                          18,
                          12,
                          8,
                          12,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('chat-mic'),
                    tooltip: 'Voice (Month 2)',
                    onPressed: widget.onMic,
                    icon: const Icon(
                      Icons.mic_none,
                      color: AurixColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: AurixSpacing.sm),
          _RoundButton(
            key: Key(widget.replying ? 'chat-stop' : 'chat-send'),
            icon: widget.replying ? Icons.stop_rounded : Icons.arrow_upward,
            tooltip: widget.replying ? 'Stop' : 'Send',
            enabled: widget.replying || canSend,
            onTap: widget.replying ? widget.onStop : _send,
          ),
        ],
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: tooltip,
        child: GestureDetector(
          onTap: enabled ? onTap : null,
          child: AnimatedContainer(
            duration: AurixDurations.normal,
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: enabled ? AurixColors.brand : null,
              color: enabled ? null : AurixColors.surfaceHigh,
              boxShadow: enabled ? AurixShadows.glow(AurixColors.cyan) : null,
            ),
            child: AnimatedSwitcher(
              duration: AurixDurations.fast,
              child: Icon(
                icon,
                key: ValueKey(icon),
                color: enabled ? Colors.white : AurixColors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
