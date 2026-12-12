import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
import '../../app/router.dart';
import '../../core/memory/memory.dart';
import '../../core/safety/safety.dart';
import '../../core/safety/safety_ui.dart';
import '../chat/chat_controller.dart';
import '../chat/chat_repository.dart';
import 'api_key_card.dart';
import 'language_picker.dart';
import 'personality_section.dart';
import 'security_section.dart';
import 'voice_section.dart';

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
    final yes = await gateAction(
      context,
      ref,
      ActionKind.changeSettings,
      title: 'Reset settings?',
      detail: 'Your name and language go back to the start, and the welcome '
          'screen shows again next time. Your AI keys and chats stay saved.',
      confirmLabel: 'Reset',
    );
    if (!yes) return;
    await ref.read(settingsProvider.notifier).reset();
    if (!mounted) return;
    _name.clear();
    setState(() => _nameChanged = false);
  }

  Future<void> _deleteAllChats() async {
    final count = ref.read(conversationsProvider).value?.length ?? 0;
    final yes = await gateAction(
      context,
      ref,
      ActionKind.deleteData,
      title: 'Delete all chats?',
      detail: 'All $count saved conversations are deleted from this phone. '
          'This cannot be undone.',
      confirmLabel: 'Delete all',
    );
    if (!yes) return;
    await ref.read(chatRepositoryProvider).deleteAll();
    ref.read(chatProvider.notifier).forget(null);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('All chats deleted.')));
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);
    final chats = ref.watch(conversationsProvider).value ?? const [];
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
                const PersonalitySection(),
                const SizedBox(height: AurixSpacing.xxl),
                const VoiceSection(),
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
                const AurixSectionHeader(
                  title: 'Safety',
                  subtitle: 'What AURIX may do, the audit log, and the '
                      'emergency stop.',
                ),
                const SizedBox(height: AurixSpacing.md),
                AurixCard(
                  key: const Key('settings-safety'),
                  onTap: () => context.push(AurixRoutes.safety),
                  child: Row(
                    children: [
                      Icon(
                        ref.watch(safetyProvider).emergencyStop
                            ? Icons.front_hand
                            : Icons.shield_outlined,
                        color: ref.watch(safetyProvider).emergencyStop
                            ? AurixColors.danger
                            : AurixColors.cyan,
                      ),
                      const SizedBox(width: AurixSpacing.md),
                      Expanded(
                        child: Text(
                          ref.watch(safetyProvider).emergencyStop
                              ? 'Emergency stop is ON'
                              : 'Safety controls',
                          style: textTheme.titleSmall,
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right,
                        color: AurixColors.textSecondary,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AurixSpacing.xxl),
                const SecuritySection(),
                const SizedBox(height: AurixSpacing.xxl),
                const AurixSectionHeader(
                  title: 'Memory',
                  subtitle: 'Facts AURIX keeps about you, on this phone only.',
                ),
                const SizedBox(height: AurixSpacing.md),
                AurixCard(
                  key: const Key('settings-memory'),
                  onTap: () => context.push(AurixRoutes.memory),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.psychology_outlined,
                        color: AurixColors.purple,
                      ),
                      const SizedBox(width: AurixSpacing.md),
                      Expanded(
                        child: Text(
                          !ref.watch(memoryEnabledProvider)
                              ? 'Memory is off'
                              : switch (ref.watch(memoriesProvider).length) {
                                  0 => 'Nothing remembered yet',
                                  1 => '1 memory',
                                  final n => '$n memories',
                                },
                          key: const Key('settings-memory-count'),
                          style: textTheme.titleSmall,
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right,
                        color: AurixColors.textSecondary,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AurixSpacing.xxl),
                const AurixSectionHeader(
                  title: 'Chat history',
                  subtitle: 'Saved only on this phone, encrypted.',
                ),
                const SizedBox(height: AurixSpacing.md),
                AurixCard(
                  child: Row(
                    children: [
                      const Icon(Icons.history, color: AurixColors.cyan),
                      const SizedBox(width: AurixSpacing.md),
                      Expanded(
                        child: Text(
                          chats.length == 1
                              ? '1 saved chat'
                              : '${chats.length} saved chats',
                          key: const Key('settings-chat-count'),
                          style: textTheme.titleSmall,
                        ),
                      ),
                      AurixButton(
                        key: const Key('settings-delete-chats'),
                        label: 'Delete all',
                        icon: Icons.delete_outline,
                        variant: AurixButtonVariant.ghost,
                        onPressed: chats.isEmpty ? null : _deleteAllChats,
                      ),
                    ],
                  ),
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
                        icon: Icons.enhanced_encryption_outlined,
                        text: 'Chats are stored in an encrypted database '
                            '(256-bit key kept in the phone\'s secure '
                            'storage). Another app or a copied file cannot '
                            'read them.',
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
                      Text('AURIX Life Assistant',
                          style: textTheme.titleMedium),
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
                        key: const Key('settings-problems'),
                        label: 'Problem log',
                        icon: Icons.bug_report_outlined,
                        variant: AurixButtonVariant.ghost,
                        onPressed: () => context.push(AurixRoutes.problems),
                      ),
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
