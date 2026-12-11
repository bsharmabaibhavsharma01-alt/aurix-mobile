import 'package:flutter/material.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/widgets/aurix_background.dart';
import '../../core/widgets/aurix_badge.dart';
import '../../core/widgets/aurix_button.dart';
import '../../core/widgets/aurix_card.dart';
import '../../core/widgets/aurix_icon_badge.dart';
import '../../core/widgets/aurix_section_header.dart';
import '../../core/widgets/aurix_text_field.dart';
import '../../core/widgets/glow_card.dart';

/// Preview of every AURIX building block: colours, text, buttons, cards,
/// badges and input. New screens are built only from these.
class DesignSystemScreen extends StatelessWidget {
  const DesignSystemScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      key: const Key('design-system-screen'),
      body: AurixBackground(
        child: SafeArea(
          bottom: false,
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              AurixSpacing.xl,
              AurixSpacing.sm,
              AurixSpacing.xl,
              AurixSpacing.xxxl + bottomInset,
            ),
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Back',
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back),
                  ),
                  const SizedBox(width: AurixSpacing.xs),
                  Text('Design system', style: textTheme.headlineSmall),
                ],
              ),
              const SizedBox(height: AurixSpacing.xxl),
              const AurixSectionHeader(
                title: 'Colours',
                subtitle: 'Black base, deep purple and neon cyan accents',
              ),
              const SizedBox(height: AurixSpacing.md),
              const Wrap(
                spacing: AurixSpacing.md,
                runSpacing: AurixSpacing.md,
                children: [
                  _Swatch('Background', '#05030A', AurixColors.background),
                  _Swatch('Surface', '#0D0A18', AurixColors.surface),
                  _Swatch('Surface high', '#151024', AurixColors.surfaceHigh),
                  _Swatch('Outline', '#2A2342', AurixColors.outline),
                  _Swatch('Purple', '#7B2FF7', AurixColors.purple),
                  _Swatch('Deep purple', '#3A0CA3', AurixColors.purpleDeep),
                  _Swatch('Neon cyan', '#00E5FF', AurixColors.cyan),
                  _Swatch('Text', '#F2F4FF', AurixColors.textPrimary),
                  _Swatch('Quiet text', '#A9A4C4', AurixColors.textSecondary),
                  _Swatch('Success', '#2EE6A6', AurixColors.success),
                  _Swatch('Warning', '#FFC857', AurixColors.warning),
                  _Swatch('Danger', '#FF4D6D', AurixColors.danger),
                ],
              ),
              const SizedBox(height: AurixSpacing.xxxl),
              const AurixSectionHeader(
                title: 'Text',
                subtitle: 'Orbitron for display, Inter for everything else',
              ),
              const SizedBox(height: AurixSpacing.md),
              Text('AURIX', style: textTheme.displayMedium),
              Text('Headline', style: textTheme.headlineMedium),
              Text('Title', style: textTheme.titleLarge),
              Text(
                'Body text is easy to read on the dark background, '
                'in English and in Hindi: नमस्ते, मैं AURIX हूँ।',
                style: textTheme.bodyLarge,
              ),
              Text(
                'Label',
                style: textTheme.labelMedium?.copyWith(
                  color: AurixColors.textSecondary,
                ),
              ),
              const SizedBox(height: AurixSpacing.xxxl),
              const AurixSectionHeader(title: 'Buttons'),
              const SizedBox(height: AurixSpacing.md),
              Wrap(
                spacing: AurixSpacing.md,
                runSpacing: AurixSpacing.md,
                children: [
                  AurixButton(label: 'Primary', onPressed: () {}),
                  AurixButton(
                    label: 'Secondary',
                    variant: AurixButtonVariant.secondary,
                    onPressed: () {},
                  ),
                  AurixButton(
                    label: 'Ghost',
                    variant: AurixButtonVariant.ghost,
                    onPressed: () {},
                  ),
                  AurixButton(
                    label: 'Delete',
                    icon: Icons.delete_outline,
                    variant: AurixButtonVariant.danger,
                    onPressed: () {},
                  ),
                  const AurixButton(
                      label: 'Loading', loading: true, onPressed: null),
                  const AurixButton(label: 'Disabled', onPressed: null),
                ],
              ),
              const SizedBox(height: AurixSpacing.md),
              AurixButton(
                label: 'Ask AURIX',
                icon: Icons.auto_awesome,
                expand: true,
                onPressed: () {},
              ),
              const SizedBox(height: AurixSpacing.xxxl),
              const AurixSectionHeader(title: 'Cards'),
              const SizedBox(height: AurixSpacing.md),
              const GlowCard(
                child: _CardText(
                  title: 'Glow card',
                  body: 'For the one thing on a screen that matters most.',
                ),
              ),
              const SizedBox(height: AurixSpacing.md),
              const AurixCard(
                child: _CardText(
                  title: 'Card',
                  body: 'For everything else: lists, settings and details.',
                ),
              ),
              const SizedBox(height: AurixSpacing.xxxl),
              const AurixSectionHeader(title: 'Badges and icons'),
              const SizedBox(height: AurixSpacing.md),
              const Wrap(
                spacing: AurixSpacing.sm,
                runSpacing: AurixSpacing.sm,
                children: [
                  AurixBadge(label: 'Info'),
                  AurixBadge(label: 'Accent', tone: AurixTone.accent),
                  AurixBadge(label: 'Done', tone: AurixTone.success),
                  AurixBadge(label: 'Check', tone: AurixTone.warning),
                  AurixBadge(label: 'Blocked', tone: AurixTone.danger),
                ],
              ),
              const SizedBox(height: AurixSpacing.lg),
              const Wrap(
                spacing: AurixSpacing.lg,
                children: [
                  AurixIconBadge(icon: Icons.chat_bubble_outline),
                  AurixIconBadge(icon: Icons.mic_none),
                  AurixIconBadge(icon: Icons.alarm),
                  AurixIconBadge(icon: Icons.shield_outlined),
                ],
              ),
              const SizedBox(height: AurixSpacing.xxxl),
              const AurixSectionHeader(title: 'Input'),
              const SizedBox(height: AurixSpacing.md),
              const AurixTextField(
                label: 'Message',
                hint: 'Ask AURIX anything…',
                icon: Icons.edit_outlined,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch(this.name, this.hex, this.color);

  final String name;
  final String hex;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SizedBox(
      width: 96,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 48,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(AurixRadius.sm),
              border: Border.all(color: AurixColors.outline),
            ),
          ),
          const SizedBox(height: AurixSpacing.xs),
          Text(name, style: textTheme.labelMedium),
          Text(
            hex,
            style: textTheme.labelSmall?.copyWith(
              color: AurixColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _CardText extends StatelessWidget {
  const _CardText({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: textTheme.titleMedium),
        const SizedBox(height: AurixSpacing.xs),
        Text(
          body,
          style: textTheme.bodyMedium?.copyWith(
            color: AurixColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
