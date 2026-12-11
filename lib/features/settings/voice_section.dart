import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/voice/voice.dart';
import '../../core/widgets/aurix_button.dart';
import '../../core/widgets/aurix_card.dart';
import '../../core/widgets/aurix_section_header.dart';

/// Settings section: voice language, auto-send, read aloud, speed, pitch.
class VoiceSection extends ConsumerWidget {
  const VoiceSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final voice = ref.watch(voiceSettingsProvider);
    final ctrl = ref.read(voiceSettingsProvider.notifier);
    final textTheme = Theme.of(context).textTheme;

    Widget toggle(String key, String title, String subtitle, bool value,
            ValueChanged<bool> onChanged) =>
        Material(
          type: MaterialType.transparency,
          child: SwitchListTile(
            key: Key(key),
            contentPadding: EdgeInsets.zero,
            activeThumbColor: AurixColors.cyan,
            title: Text(title, style: textTheme.titleSmall),
            subtitle: Text(
              subtitle,
              style: textTheme.bodySmall?.copyWith(
                color: AurixColors.textSecondary,
              ),
            ),
            value: value,
            onChanged: onChanged,
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AurixSectionHeader(
          title: 'Voice',
          subtitle: 'Talk to AURIX and hear its answers.',
        ),
        const SizedBox(height: AurixSpacing.md),
        AurixCard(
          padding: const EdgeInsets.all(AurixSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Voice language', style: textTheme.titleSmall),
              const SizedBox(height: AurixSpacing.sm),
              Wrap(
                spacing: AurixSpacing.sm,
                children: [
                  for (final l in VoiceLanguage.values)
                    ChoiceChip(
                      key: Key('voice-lang-${l.name}'),
                      label: Text(l.label),
                      selected: voice.language == l,
                      selectedColor: AurixColors.purple.withValues(alpha: 0.4),
                      onSelected: (_) => ctrl.setLanguage(l),
                    ),
                ],
              ),
              Text(
                voice.language.description,
                style: textTheme.bodySmall?.copyWith(
                  color: AurixColors.textSecondary,
                ),
              ),
              const SizedBox(height: AurixSpacing.sm),
              toggle(
                'voice-autosend',
                'Send when I stop talking',
                'Off: the words go into the message box first',
                voice.autoSend,
                ctrl.setAutoSend,
              ),
              toggle(
                'voice-readaloud',
                'Read answers aloud',
                'AURIX speaks every answer',
                voice.readAloud,
                ctrl.setReadAloud,
              ),
              const SizedBox(height: AurixSpacing.sm),
              Text('Speaking speed', style: textTheme.titleSmall),
              Slider(
                key: const Key('voice-rate'),
                value: voice.rate,
                min: 0.3,
                max: 0.7,
                divisions: 8,
                label: voice.rate < 0.45
                    ? 'Slow'
                    : (voice.rate > 0.55 ? 'Fast' : 'Normal'),
                onChanged: ctrl.setRate,
              ),
              Text('Voice pitch', style: textTheme.titleSmall),
              Slider(
                key: const Key('voice-pitch'),
                value: voice.pitch,
                min: 0.7,
                max: 1.3,
                divisions: 6,
                onChanged: ctrl.setPitch,
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: AurixButton(
                  key: const Key('voice-test'),
                  label: 'Hear a sample',
                  icon: Icons.volume_up_outlined,
                  variant: AurixButtonVariant.secondary,
                  onPressed: () {
                    final locale = ref.read(voiceLocaleProvider);
                    ref.read(voiceOutputProvider).speak(
                          locale == 'hi-IN'
                              ? 'नमस्ते! मैं AURIX हूँ। आज मैं आपकी क्या मदद करूँ?'
                              : 'Hello! I am AURIX. How can I help you today?',
                          localeId: locale,
                          rate: voice.rate,
                          pitch: voice.pitch,
                        );
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
