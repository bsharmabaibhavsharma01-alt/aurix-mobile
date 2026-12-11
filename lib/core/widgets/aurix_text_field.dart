import 'package:flutter/material.dart';

import '../../app/theme/aurix_colors.dart';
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
  });

  final TextEditingController? controller;
  final String? label;
  final String? hint;
  final IconData? icon;

  /// Hide the text, for passwords and API keys.
  final bool obscure;
  final ValueChanged<String>? onSubmitted;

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
      cursorColor: AurixColors.cyan,
      style: const TextStyle(color: AurixColors.textPrimary, fontSize: 15),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: icon == null
            ? null
            : Icon(icon, color: AurixColors.textSecondary),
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
      ),
    );
  }
}
