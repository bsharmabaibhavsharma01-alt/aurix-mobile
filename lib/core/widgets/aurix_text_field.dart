import 'package:flutter/material.dart';

import '../../app/theme/aurix_colors.dart';
import '../../app/theme/aurix_theme.dart';
import '../design/aurix_tokens.dart';

/// Dark input box with a neon cyan border when focused.
class AurixTextField extends StatelessWidget {
  const AurixTextField({
    super.key,
    this.controller,
    this.label,
    this.hint,
    this.icon,
    this.obscure = false,
    this.onSubmitted,
    this.onChanged,
    this.suffix,
    this.maxLength,
    this.textInputAction,
    this.autofocus = false,
    this.enabled = true,
    this.minLines,
    this.maxLines = 1,
    this.focusNode,
    this.keyboardType,
    this.autocorrect = true,
  });

  final TextEditingController? controller;
  final String? label;
  final String? hint;
  final IconData? icon;

  /// Hide the text, for passwords and API keys.
  final bool obscure;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;

  /// Widget at the end of the box, such as a show/hide button.
  final Widget? suffix;
  final int? maxLength;
  final TextInputAction? textInputAction;
  final bool autofocus;
  final bool enabled;
  final int? minLines;
  final int? maxLines;
  final FocusNode? focusNode;
  final TextInputType? keyboardType;
  final bool autocorrect;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(AurixRadius.md),
          borderSide: BorderSide(color: color, width: width),
        );

    return TextField(
      controller: controller,
      obscureText: obscure,
      onSubmitted: onSubmitted,
      onChanged: onChanged,
      maxLength: maxLength,
      textInputAction: textInputAction,
      autofocus: autofocus,
      enabled: enabled,
      minLines: minLines,
      maxLines: obscure ? 1 : maxLines,
      focusNode: focusNode,
      keyboardType: keyboardType,
      autocorrect: autocorrect && !obscure,
      enableSuggestions: !obscure,
      cursorColor: AurixColors.cyan,
      style: const TextStyle(
        color: AurixColors.textPrimary,
        fontSize: 15,
        fontFamily: AurixTheme.bodyFont,
        fontFamilyFallback: AurixTheme.fallbackFonts,
      ),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: icon == null
            ? null
            : Icon(icon, color: AurixColors.textSecondary),
        suffixIcon: suffix,
        counterStyle: const TextStyle(color: AurixColors.textSecondary),
        filled: true,
        fillColor: AurixColors.surfaceHigh,
        labelStyle: const TextStyle(color: AurixColors.textSecondary),
        floatingLabelStyle: const TextStyle(color: AurixColors.cyan),
        hintStyle: TextStyle(
          color: AurixColors.textSecondary.withValues(alpha: 0.7),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AurixSpacing.lg,
          vertical: AurixSpacing.lg,
        ),
        border: border(AurixColors.outline, 1),
        enabledBorder: border(AurixColors.outline, 1),
        focusedBorder: border(AurixColors.cyan, 1.5),
        disabledBorder: border(AurixColors.outline.withValues(alpha: 0.5), 1),
      ),
    );
  }
}
