import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/ai/persona.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/widgets/aurix_card.dart';
import '../../core/widgets/aurix_section_header.dart';
import '../../core/widgets/aurix_text_field.dart';

/// Settings section: how AURIX talks (personality, reply length and
/// language, emojis) and the user's own notes for AURIX.
class PersonalitySection extends ConsumerStatefulWidget {
  const PersonalitySection({super.key});

  @override
  ConsumerState<PersonalitySection> createState() => _PersonalitySectionState();
}

class _PersonalitySectionState extends ConsumerState<PersonalitySection> {
  late final TextEditingController _about;
  bool _aboutChanged = false;

  @override
  void initState() {
    super.initState();
    _about = TextEditingController(text: ref.read(personaProvider).aboutMe);
  }

  @override
  void dispose() {
    _about.dispose();
    super.dispose();
  }

  Future<void> _saveAbout() async {
    FocusScope.of(context).unfocus();
    await ref.read(personaProvider.notifier).setAboutMe(_about.text);
    if (!mounted) return;
    setState(() => _aboutChanged = false);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Saved. AURIX will keep this in mind.')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final persona = ref.watch(personaProvider);
    final controller = ref.read(personaProvider.notifier);
    final textTheme = Theme.of(context).textTheme;

    Widget label(String text) => Padding(
          padding: const EdgeInsets.only(
            top: AurixSpacing.lg,
            bottom: AurixSpacing.sm,
          ),
          child: Text(text, style: textTheme.titleSmall),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AurixSectionHeader(
          title: 'AURIX personality',
          subtitle: 'How AURIX talks to you in chat.',
        ),
        const SizedBox(height: AurixSpacing.md),
        for (final p in Personality.values) ...[
          _PersonalityTile(
            personality: p,
            selected: p == persona.personality,
            onTap: () {
              HapticFeedback.selectionClick();
              controller.setPersonality(p);
            },
          ),
          const SizedBox(height: AurixSpacing.sm),
        ],
        AurixCard(
          key: const Key('persona-preview'),
          padding: const EdgeInsets.all(AurixSpacing.lg),
          child: Row(
            children: [
              const Icon(Icons.format_quote, color: AurixColors.purple),
              const SizedBox(width: AurixSpacing.sm),
              Expanded(
                child: Text(
                  persona.personality.sample,
                  style: textTheme.bodyMedium?.copyWith(
                    fontStyle: FontStyle.italic,
                    color: AurixColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        label('Reply length'),
        _Segments<ReplyLength>(
          keyPrefix: 'length',
          values: ReplyLength.values,
          selected: persona.length,
          labelOf: (v) => v.label,
          onChanged: controller.setLength,
        ),
        label('Reply language'),
        _Segments<ReplyLanguage>(
          keyPrefix: 'reply-lang',
          values: ReplyLanguage.values,
          selected: persona.language,
          labelOf: (v) => v.label,
          onChanged: controller.setLanguage,
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            persona.language.description,
            key: const Key('reply-lang-description'),
            style: textTheme.bodySmall?.copyWith(
              color: AurixColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(height: AurixSpacing.sm),
        Material(
          type: MaterialType.transparency,
          child: SwitchListTile(
            key: const Key('persona-emojis'),
            contentPadding: EdgeInsets.zero,
            activeThumbColor: AurixColors.cyan,
            title: Text('Use emojis', style: textTheme.titleSmall),
            subtitle: Text(
              'A few fitting emojis in replies',
              style: textTheme.bodySmall?.copyWith(
                color: AurixColors.textSecondary,
              ),
            ),
            value: persona.emojis,
            onChanged: controller.setEmojis,
          ),
        ),
        label('About you (optional)'),
        AurixTextField(
          key: const Key('persona-about'),
          controller: _about,
          hint: 'For example: I study ICSE Class 10, I like examples from '
              'cricket, keep maths step by step.',
          minLines: 3,
          maxLines: 6,
          maxLength: aboutMeLimit,
          onChanged: (v) => setState(
            () => _aboutChanged = v.trim() != persona.aboutMe,
          ),
        ),
        if (_aboutChanged)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              key: const Key('persona-about-save'),
              onPressed: _saveAbout,
              icon: const Icon(Icons.check),
              label: const Text('Save'),
            ),
          ),
      ],
    );
  }
}

class _PersonalityTile extends StatelessWidget {
  const _PersonalityTile({
    required this.personality,
    required this.selected,
    required this.onTap,
  });

  final Personality personality;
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
          color: selected
              ? Color.alphaBlend(
                  AurixColors.purple.withValues(alpha: 0.18),
                  AurixColors.surfaceHigh,
                )
              : AurixColors.surfaceHigh,
          border: Border.all(
            color: selected ? AurixColors.purple : AurixColors.outline,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: Key('personality-${personality.name}'),
            borderRadius: BorderRadius.circular(AurixRadius.md),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AurixSpacing.lg,
                vertical: AurixSpacing.md,
              ),
              child: Row(
                children: [
                  Icon(
                    personality.icon,
                    color:
                        selected ? AurixColors.cyan : AurixColors.textSecondary,
                  ),
                  const SizedBox(width: AurixSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(personality.label, style: textTheme.titleSmall),
                        Text(
                          personality.description,
                          style: textTheme.bodySmall?.copyWith(
                            color: AurixColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (selected)
                    const Icon(Icons.check_circle, color: AurixColors.cyan),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A row of equal-width choices; the chosen one glows.
class _Segments<T> extends StatelessWidget {
  const _Segments({
    required this.keyPrefix,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onChanged,
  });

  final String keyPrefix;
  final List<T> values;
  final T selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AurixColors.surfaceHigh,
        borderRadius: BorderRadius.circular(AurixRadius.md),
        border: Border.all(color: AurixColors.outline),
      ),
      child: Row(
        children: [
          for (final v in values)
            Expanded(
              child: GestureDetector(
                key: Key('$keyPrefix-${(v as Enum).name}'),
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.selectionClick();
                  onChanged(v);
                },
                child: AnimatedContainer(
                  duration: AurixDurations.normal,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    gradient: v == selected ? AurixColors.brand : null,
                    borderRadius: BorderRadius.circular(AurixRadius.sm),
                  ),
                  child: Text(
                    labelOf(v),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: v == selected
                              ? Colors.white
                              : AurixColors.textSecondary,
                        ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
