import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/ai/ai_keys.dart';
import '../../core/ai/key_test.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/widgets/aurix_badge.dart';
import '../../core/widgets/aurix_button.dart';
import '../../core/widgets/aurix_card.dart';
import '../../core/widgets/aurix_icon_badge.dart';
import '../../core/widgets/aurix_text_field.dart';

/// One AI service's key: shows it masked when saved, or a box to paste it.
class ApiKeyCard extends ConsumerStatefulWidget {
  const ApiKeyCard({
    super.key,
    required this.service,
    required this.role,
    this.canTest = false,
  });

  final AiService service;

  /// "Main brain" or "Backup".
  final String role;

  /// Show a "Test" button that checks the saved key with the service.
  final bool canTest;

  @override
  ConsumerState<ApiKeyCard> createState() => _ApiKeyCardState();
}

class _ApiKeyCardState extends ConsumerState<ApiKeyCard> {
  final _controller = TextEditingController();
  bool _editing = false;
  bool _hidden = true;
  bool _saving = false;
  bool _testing = false;
  List<String> _warnings = const [];

  AiService get _service => widget.service;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    setState(() => _saving = true);
    await ref.read(aiKeysProvider.notifier).save(_service, text);
    if (!mounted) return;
    setState(() {
      _saving = false;
      _editing = false;
      _hidden = true;
      _warnings = const [];
    });
    _controller.clear();
    _snack('${_service.label} key saved on this phone, encrypted.');
  }

  Future<void> _remove() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AurixColors.surfaceHigh,
        title: Text('Remove the ${_service.label} key?'),
        content: Text(
          'AURIX will stop using ${_service.label} until you add a key again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('confirm-remove-key'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Remove',
              style: TextStyle(color: AurixColors.danger),
            ),
          ),
        ],
      ),
    );
    if (yes != true) return;
    await ref.read(aiKeysProvider.notifier).remove(_service);
    if (mounted) _snack('${_service.label} key removed.');
  }

  Future<void> _test(String key) async {
    setState(() => _testing = true);
    final result = await testKey(ref, _service, key);
    if (!mounted) return;
    setState(() => _testing = false);
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AurixColors.surfaceHigh,
        icon: Icon(
          result.ok ? Icons.check_circle : Icons.error_outline,
          color: result.ok ? AurixColors.success : AurixColors.danger,
          size: 40,
        ),
        title: Text(result.ok ? 'Key works' : 'Key problem'),
        content: Text(result.message, key: const Key('key-test-result')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final keys = ref.watch(aiKeysProvider);
    final saved = keys.value?.of(_service);
    final hasKey = (saved ?? '').isNotEmpty;
    final showForm = !hasKey || _editing;
    final id = _service.id;

    return AurixCard(
      key: Key('key-card-$id'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AurixIconBadge(
                icon: _service == AiService.gemini
                    ? Icons.auto_awesome
                    : Icons.bolt,
              ),
              const SizedBox(width: AurixSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_service.label, style: textTheme.titleMedium),
                    Text(
                      widget.role,
                      style: textTheme.bodySmall?.copyWith(
                        color: AurixColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (keys.isLoading)
                const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                AurixBadge(
                  key: Key('key-status-$id'),
                  label: hasKey ? 'Saved' : 'Not set',
                  tone: hasKey ? AurixTone.success : AurixTone.warning,
                ),
            ],
          ),
          const SizedBox(height: AurixSpacing.lg),
          if (!showForm) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AurixSpacing.md),
              decoration: BoxDecoration(
                color: AurixColors.surfaceHigh,
                borderRadius: BorderRadius.circular(AurixRadius.sm),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.lock_outline,
                    size: 18,
                    color: AurixColors.success,
                  ),
                  const SizedBox(width: AurixSpacing.sm),
                  Expanded(
                    child: Text(
                      maskKey(saved!),
                      key: Key('key-masked-$id'),
                      style: textTheme.bodyMedium?.copyWith(
                        letterSpacing: 1,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AurixSpacing.md),
            Wrap(
              spacing: AurixSpacing.sm,
              runSpacing: AurixSpacing.sm,
              children: [
                if (widget.canTest)
                  AurixButton(
                    key: Key('key-test-$id'),
                    label: 'Test',
                    icon: Icons.network_check,
                    loading: _testing,
                    onPressed: () => _test(saved),
                  ),
                AurixButton(
                  key: Key('key-change-$id'),
                  label: 'Change',
                  icon: Icons.edit_outlined,
                  variant: AurixButtonVariant.secondary,
                  onPressed: () => setState(() => _editing = true),
                ),
                AurixButton(
                  key: Key('key-remove-$id'),
                  label: 'Remove',
                  icon: Icons.delete_outline,
                  variant: AurixButtonVariant.ghost,
                  onPressed: _remove,
                ),
              ],
            ),
          ] else ...[
            AurixTextField(
              key: Key('key-field-$id'),
              controller: _controller,
              label: '${_service.label} API key',
              hint: 'Paste your key (${_service.keyPrefix}…)',
              icon: Icons.key_outlined,
              obscure: _hidden,
              autocorrect: false,
              keyboardType: TextInputType.visiblePassword,
              textInputAction: TextInputAction.done,
              onChanged: (v) =>
                  setState(() => _warnings = keyWarnings(_service, v)),
              onSubmitted: (_) => _save(),
              suffix: IconButton(
                key: Key('key-eye-$id'),
                tooltip: _hidden ? 'Show key' : 'Hide key',
                icon: Icon(
                  _hidden
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: AurixColors.textSecondary,
                ),
                onPressed: () => setState(() => _hidden = !_hidden),
              ),
            ),
            for (final w in _warnings)
              Padding(
                padding: const EdgeInsets.only(top: AurixSpacing.sm),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_outline,
                      size: 16,
                      color: AurixColors.warning,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        w,
                        style: textTheme.bodySmall?.copyWith(
                          color: AurixColors.warning,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: AurixSpacing.sm),
            SelectableText(
              'Free key: ${_service.keySite}',
              style: textTheme.bodySmall?.copyWith(
                color: AurixColors.textSecondary,
              ),
            ),
            const SizedBox(height: AurixSpacing.md),
            Wrap(
              spacing: AurixSpacing.sm,
              runSpacing: AurixSpacing.sm,
              children: [
                AurixButton(
                  key: Key('key-save-$id'),
                  label: 'Save key',
                  icon: Icons.lock_outline,
                  loading: _saving,
                  onPressed: _save,
                ),
                if (_editing)
                  AurixButton(
                    label: 'Cancel',
                    variant: AurixButtonVariant.ghost,
                    onPressed: () => setState(() {
                      _editing = false;
                      _controller.clear();
                      _warnings = const [];
                    }),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
