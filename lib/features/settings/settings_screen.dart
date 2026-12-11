import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/build_info.dart';
import '../../app/theme/aurix_colors.dart';
import '../../core/ai/ai_keys.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/widgets/aurix_background.dart';
import '../../core/widgets/aurix_button.dart';
import '../../core/widgets/aurix_card.dart';
import '../../core/widgets/aurix_section_header.dart';
import '../../core/widgets/aurix_text_field.dart';
import 'api_key_card.dart';
import 'language_picker.dart';

/// Settings: your name, language, AI keys, privacy and app details.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late final TextEditingController _name;
  bool _nameChanged = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: ref.read(settingsProvider).name);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _saveName() async {
    FocusScope.of(context).unfocus();
    await ref.read(settingsProvider.notifier).setName(_name.text);
    if (!mounted) return;
    setState(() => _nameChanged = false);
    final first = ref.read(settingsProvider).firstName;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            first.isEmpty ? 'Name cleared.' : 'Nice to meet you, $first!',
          ),
        ),
      );
  }

  Future<void> _reset() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AurixColors.surfaceHigh,
        title: const Text('Reset settings?'),
        content: const Text(
          'Your name and language go back to the start, and the welcome '
          'screen shows again next time. Your AI keys stay saved.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('confirm-reset'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Reset',
              style: TextStyle(color: AurixColors.danger),
            ),
          ),
        ],
      ),
    );
    if (yes != true) return;
    await ref.read(settingsProvider.notifier).reset();
    if (!mounted) return;
    _name.clear();
    setState(() => _nameChanged = false);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);
    final bottom = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      key: const Key('screen-settings'),
      appBar: AppBar(
        backgroundColor: AurixColors.background,
        surfaceTintColor: Colors.transparent,
        title: const Text('Settings'),
      ),
      body: AurixBackground(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final side = width > 720 ? (width - 640) / 2 : 20.0;
            return ListView(
              key: const Key('settings-list'),
              padding: EdgeInsets.fromLTRB(side, 8, side, 32 + bottom),
              children: [
                const AurixSectionHeader(
                  title: 'You',
                  subtitle: 'AURIX greets you by this name.',
                ),
                const SizedBox(height: AurixSpacing.md),
                AurixTextField(
                  key: const Key('settings-name'),
                  controller: _name,
                  label: 'Your name',
                  hint: 'For example, Baibhav',
                  icon: Icons.person_outline,
                  maxLength: 40,
                  textInputAction: TextInputAction.done,
                  onChanged: (v) => setState(
                    () => _nameChanged = v.trim() != settings.name,
                  ),
                  onSubmitted: (_) => _saveName(),
                  suffix: _nameChanged
                      ? IconButton(
                          key: const Key('settings-name-save'),
                          tooltip: 'Save name',
                          icon: const Icon(
                            Icons.check_circle,
                            color: AurixColors.cyan,
                          ),
                          onPressed: _saveName,
                        )
                      : null,
                ),
                const SizedBox(height: AurixSpacing.lg),
                const AurixSectionHeader(
                  title: 'Language',
                  subtitle: 'Used for greetings now, and for AI replies.',
                ),
                const SizedBox(height: AurixSpacing.md),
                LanguagePicker(
                  value: settings.language,
                  onChanged: (l) =>
                      ref.read(settingsProvider.notifier).setLanguage(l),
                ),
                const SizedBox(height: AurixSpacing.xxl),
                const AurixSectionHeader(
                  title: 'AI keys',
                  subtitle: 'Both are free. Gemini answers first; Groq takes '
                      'over when Gemini is busy.',
                ),
                const SizedBox(height: AurixSpacing.md),
                const ApiKeyCard(
                  service: AiService.gemini,
                  role: 'Main brain, by Google',
                  canTest: true,
                ),
                const SizedBox(height: AurixSpacing.md),
                const ApiKeyCard(
                  service: AiService.groq,
                  role: 'Backup brain, very fast',
                  canTest: true,
                ),
                const SizedBox(height: AurixSpacing.xxl),
                const AurixSectionHeader(title: 'Privacy'),
                const SizedBox(height: AurixSpacing.md),
                AurixCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      _PrivacyLine(
                        icon: Icons.lock_outline,
                        text: 'Your keys are encrypted with the phone\'s own '
                            'security chip (Android Keystore, iPhone Keychain).',
                      ),
                      _PrivacyLine(
                        icon: Icons.phonelink_lock_outlined,
                        text: 'Keys never leave this phone except to reach '
                            'the service they belong to.',
                      ),
                      _PrivacyLine(
                        icon: Icons.money_off_outlined,
                        text: 'AURIX uses only free AI plans. Never add a '
                            'card or billing to these accounts.',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AurixSpacing.xxl),
                const AurixSectionHeader(title: 'About'),
                const SizedBox(height: AurixSpacing.md),
                AurixCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('AURIX Life Assistant', style: textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text(
                        'Version ${BuildInfo.version} · build '
                        '${BuildInfo.buildNumber} · Day ${BuildInfo.devDay}',
                        key: const Key('settings-version'),
                        style: textTheme.bodySmall?.copyWith(
                          color: AurixColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AurixSpacing.md),
                      AurixButton(
                        label: 'Open-source licences',
                        icon: Icons.article_outlined,
                        variant: AurixButtonVariant.ghost,
                        onPressed: () => showLicensePage(
                          context: context,
                          applicationName: 'AURIX',
                          applicationVersion: BuildInfo.version,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AurixSpacing.lg),
                Center(
                  child: AurixButton(
                    key: const Key('settings-reset'),
                    label: 'Reset settings',
                    icon: Icons.restart_alt,
                    variant: AurixButtonVariant.ghost,
                    onPressed: _reset,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _PrivacyLine extends StatelessWidget {
  const _PrivacyLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AurixColors.cyan),
          const SizedBox(width: AurixSpacing.md),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AurixColors.textSecondary,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
