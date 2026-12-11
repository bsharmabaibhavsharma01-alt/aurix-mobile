import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/settings/app_language.dart';

/// Three choices (English, हिन्दी, Hinglish), each with a sample line.
class LanguagePicker extends StatelessWidget {
  const LanguagePicker({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final AppLanguage value;
  final ValueChanged<AppLanguage> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final language in AppLanguage.values) ...[
          _LanguageOption(
            language: language,
            selected: language == value,
            onTap: () {
              HapticFeedback.selectionClick();
              onChanged(language);
            },
          ),
          if (language != AppLanguage.values.last)
            const SizedBox(height: AurixSpacing.sm),
        ],
      ],
    );
  }
}

class _LanguageOption extends StatelessWidget {
  const _LanguageOption({
    required this.language,
    required this.selected,
    required this.onTap,
  });

  final AppLanguage language;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      selected: selected,
      button: true,
      child: AnimatedContainer(
        duration: AurixDurations.normal,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AurixRadius.md),
          // Opaque, so the glow below does not show through.
          color: selected
              ? Color.alphaBlend(
                  AurixColors.cyan.withValues(alpha: 0.10),
                  AurixColors.surfaceHigh,
                )
              : AurixColors.surfaceHigh,
          border: Border.all(
            color: selected ? AurixColors.cyan : AurixColors.outline,
            width: selected ? 1.5 : 1,
          ),
          boxShadow: selected
              ? AurixShadows.glow(AurixColors.cyan, strength: 0.6)
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: Key('language-${language.code}'),
            borderRadius: BorderRadius.circular(AurixRadius.md),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AurixSpacing.lg,
                vertical: AurixSpacing.md,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(language.label, style: textTheme.titleMedium),
                        const SizedBox(height: 2),
                        Text(
                          language.sample,
                          style: textTheme.bodySmall?.copyWith(
                            color: AurixColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedSwitcher(
                    duration: AurixDurations.normal,
                    child: Icon(
                      selected
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      key: ValueKey(selected),
                      color: selected
                          ? AurixColors.cyan
                          : AurixColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
