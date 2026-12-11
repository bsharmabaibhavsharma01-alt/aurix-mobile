import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/settings/app_language.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/widgets/aurix_background.dart';
import '../../core/widgets/aurix_button.dart';
import '../../core/widgets/aurix_logo.dart';
import '../../core/widgets/aurix_text_field.dart';
import '../../core/widgets/aurix_wordmark.dart';
import '../settings/language_picker.dart';

/// First-run welcome: asks the user's name and language. Shown once, after
/// the splash; it can be skipped.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key, required this.onDone});

  /// Called after the user continues or skips.
  final VoidCallback onDone;

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen>
    with SingleTickerProviderStateMixin {
  final _name = TextEditingController();
  late AppLanguage _language;
  late final AnimationController _glow;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsProvider);
    _name.text = settings.name;
    _language = settings.language;
    _glow = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _glow.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _finish({required bool save}) async {
    final controller = ref.read(settingsProvider.notifier);
    if (save) {
      await controller.setName(_name.text);
      await controller.setLanguage(_language);
    }
    await controller.completeOnboarding();
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      key: const Key('screen-welcome'),
      body: AurixBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: ListView(
                padding: const EdgeInsets.all(AurixSpacing.xxl),
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      key: const Key('welcome-skip'),
                      onPressed: () => _finish(save: false),
                      child: const Text('Skip'),
                    ),
                  ),
                  Center(
                    child: AnimatedBuilder(
                      animation: _glow,
                      builder: (context, _) => AurixLogo(
                        size: 88,
                        rotation: _glow.value * 0.25,
                        glow: 0.6 + 0.4 * _glow.value,
                      ),
                    ),
                  ),
                  const SizedBox(height: AurixSpacing.lg),
                  const Center(child: AurixWordmark(fontSize: 28)),
                  const SizedBox(height: AurixSpacing.xxl),
                  Text(
                    'Hi! I\'m AURIX, your personal AI life assistant.',
                    textAlign: TextAlign.center,
                    style: textTheme.titleLarge,
                  ),
                  const SizedBox(height: AurixSpacing.sm),
                  Text(
                    'Two quick things so I can talk to you properly.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AurixColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AurixSpacing.xxl),
                  Text('What should I call you?', style: textTheme.titleMedium),
                  const SizedBox(height: AurixSpacing.sm),
                  AurixTextField(
                    key: const Key('welcome-name'),
                    controller: _name,
                    label: 'Your name',
                    icon: Icons.person_outline,
                    maxLength: 40,
                    textInputAction: TextInputAction.done,
                  ),
                  const SizedBox(height: AurixSpacing.md),
                  Text('Which language?', style: textTheme.titleMedium),
                  const SizedBox(height: AurixSpacing.sm),
                  LanguagePicker(
                    value: _language,
                    onChanged: (l) => setState(() => _language = l),
                  ),
                  const SizedBox(height: AurixSpacing.xxl),
                  AurixButton(
                    key: const Key('welcome-continue'),
                    label: 'Let\'s go',
                    icon: Icons.arrow_forward,
                    expand: true,
                    onPressed: () => _finish(save: true),
                  ),
                  const SizedBox(height: AurixSpacing.md),
                  Text(
                    'You can change these any time in Settings.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall?.copyWith(
                      color: AurixColors.textSecondary,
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
