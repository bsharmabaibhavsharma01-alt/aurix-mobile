import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/aurix_colors.dart';
import '../design/aurix_tokens.dart';

enum AurixButtonVariant { primary, secondary, ghost, danger }

/// AURIX button: gradient (primary), outline (secondary), text-only (ghost)
/// or red (danger). Shrinks slightly when pressed. Pass `onPressed: null`
/// to disable it, or `loading: true` to show a spinner.
class AurixButton extends StatefulWidget {
  const AurixButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = AurixButtonVariant.primary,
    this.loading = false,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final AurixButtonVariant variant;
  final bool loading;

  /// Fill the available width.
  final bool expand;

  @override
  State<AurixButton> createState() => _AurixButtonState();
}

class _AurixButtonState extends State<AurixButton> {
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null && !widget.loading;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  void _handleTap() {
    HapticFeedback.selectionClick();
    widget.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final look = _ButtonLook.of(widget.variant);
    final textStyle = Theme.of(context).textTheme.labelLarge?.copyWith(
          color: look.foreground,
          fontWeight: FontWeight.w600,
        );

    final content = Row(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.loading)
          SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: look.foreground,
            ),
          )
        else if (widget.icon != null)
          Icon(widget.icon, size: 18, color: look.foreground),
        if (widget.loading || widget.icon != null)
          const SizedBox(width: AurixSpacing.sm),
        Flexible(
          child: Text(
            widget.label,
            style: textStyle,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );

    return Semantics(
      button: true,
      enabled: _enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _enabled ? (_) => _setPressed(true) : null,
        onTapUp: _enabled ? (_) => _setPressed(false) : null,
        onTapCancel: _enabled ? () => _setPressed(false) : null,
        onTap: _enabled ? _handleTap : null,
        child: AnimatedScale(
          scale: _pressed ? 0.97 : 1,
          duration: AurixDurations.fast,
          child: AnimatedOpacity(
            opacity: widget.onPressed == null ? 0.45 : 1,
            duration: AurixDurations.normal,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(
                horizontal: AurixSpacing.xl,
                vertical: AurixSpacing.md,
              ),
              decoration: BoxDecoration(
                gradient: look.gradient,
                color: look.gradient == null ? look.fill : null,
                borderRadius: BorderRadius.circular(AurixRadius.md),
                border: look.border == null
                    ? null
                    : Border.all(color: look.border!, width: 1.2),
                boxShadow: _enabled && look.glow != null
                    ? AurixShadows.glow(
                        look.glow!,
                        strength: _pressed ? 1.4 : 1,
                      )
                    : null,
              ),
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}

class _ButtonLook {
  const _ButtonLook({
    required this.foreground,
    this.gradient,
    this.fill,
    this.border,
    this.glow,
  });

  final Color foreground;
  final Gradient? gradient;
  final Color? fill;
  final Color? border;
  final Color? glow;

  static _ButtonLook of(AurixButtonVariant variant) {
    switch (variant) {
      case AurixButtonVariant.primary:
        return const _ButtonLook(
          foreground: Colors.white,
          gradient: AurixColors.brand,
          glow: AurixColors.purple,
        );
      case AurixButtonVariant.secondary:
        return _ButtonLook(
          foreground: AurixColors.cyan,
          fill: AurixColors.cyan.withValues(alpha: 0.08),
          border: AurixColors.cyan.withValues(alpha: 0.6),
        );
      case AurixButtonVariant.ghost:
        return const _ButtonLook(
          foreground: AurixColors.textPrimary,
          fill: Colors.transparent,
        );
      case AurixButtonVariant.danger:
        return _ButtonLook(
          foreground: Colors.white,
          fill: AurixColors.danger.withValues(alpha: 0.9),
          glow: AurixColors.danger,
        );
    }
  }
}
