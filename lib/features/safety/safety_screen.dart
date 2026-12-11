import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/safety/safety.dart';
import '../../core/widgets/aurix_background.dart';
import '../../core/widgets/aurix_button.dart';
import '../../core/widgets/aurix_card.dart';
import '../../core/widgets/aurix_section_header.dart';

/// Safety controls: emergency stop, a level for every kind of action, and
/// the audit log.
class SafetyScreen extends ConsumerWidget {
  const SafetyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final policy = ref.watch(safetyProvider);
    final controller = ref.read(safetyProvider.notifier);
    final textTheme = Theme.of(context).textTheme;
    final bottom = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      key: const Key('screen-safety'),
      appBar: AppBar(
        backgroundColor: AurixColors.background,
        surfaceTintColor: Colors.transparent,
        title: const Text('Safety'),
        actions: [
          IconButton(
            key: const Key('safety-audit'),
            tooltip: 'Audit log',
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: () => context.push(AurixRoutes.audit),
          ),
        ],
      ),
      body: AurixBackground(
        child: ListView(
          key: const Key('safety-list'),
          padding: EdgeInsets.fromLTRB(20, 8, 20, 32 + bottom),
          children: [
            _EmergencyStopCard(
              on: policy.emergencyStop,
              onChanged: (v) {
                HapticFeedback.heavyImpact();
                controller.setEmergencyStop(v);
              },
            ),
            const SizedBox(height: AurixSpacing.xxl),
            const AurixSectionHeader(
              title: 'What AURIX may do',
              subtitle: 'Safe: does it. Ask first: asks you every time. '
                  'Blocked: never. Some actions can never be set to Safe.',
            ),
            const SizedBox(height: AurixSpacing.md),
            for (final kind in ActionKind.values) ...[
              AurixCard(
                key: Key('safety-${kind.name}'),
                padding: const EdgeInsets.all(AurixSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(kind.icon, color: AurixColors.cyan, size: 20),
                        const SizedBox(width: AurixSpacing.sm),
                        Expanded(
                          child: Text(kind.label, style: textTheme.titleSmall),
                        ),
                      ],
                    ),
                    const SizedBox(height: AurixSpacing.md),
                    _LevelPicker(
                      kind: kind,
                      value: policy.levelOf(kind),
                      onChanged: (l) => controller.setLevel(kind, l),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AurixSpacing.sm),
            ],
            const SizedBox(height: AurixSpacing.md),
            Center(
              child: AurixButton(
                key: const Key('safety-reset'),
                label: 'Reset to recommended',
                icon: Icons.restart_alt,
                variant: AurixButtonVariant.ghost,
                onPressed: controller.resetLevels,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmergencyStopCard extends StatelessWidget {
  const _EmergencyStopCard({required this.on, required this.onChanged});

  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AnimatedContainer(
      duration: AurixDurations.normal,
      padding: const EdgeInsets.all(AurixSpacing.lg),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AurixRadius.lg),
        color: on
            ? Color.alphaBlend(
                AurixColors.danger.withValues(alpha: 0.22),
                AurixColors.surface,
              )
            : AurixColors.surface,
        border: Border.all(
          color: on ? AurixColors.danger : AurixColors.outline,
          width: on ? 1.5 : 1,
        ),
        boxShadow: on ? AurixShadows.glow(AurixColors.danger) : null,
      ),
      child: Row(
        children: [
          Icon(
            Icons.front_hand,
            size: 36,
            color: on ? AurixColors.danger : AurixColors.textSecondary,
          ),
          const SizedBox(width: AurixSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Emergency stop', style: textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  on
                      ? 'ON: AURIX answers nothing and does nothing.'
                      : 'Stops all AI answers and actions at once.',
                  style: textTheme.bodySmall?.copyWith(
                    color: on
                        ? AurixColors.textPrimary
                        : AurixColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Material(
            type: MaterialType.transparency,
            child: Switch(
              key: const Key('safety-stop'),
              value: on,
              activeThumbColor: AurixColors.danger,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}

class _LevelPicker extends StatelessWidget {
  const _LevelPicker({
    required this.kind,
    required this.value,
    required this.onChanged,
  });

  final ActionKind kind;
  final SafetyLevel value;
  final ValueChanged<SafetyLevel> onChanged;

  static Color _color(SafetyLevel l) => switch (l) {
        SafetyLevel.safe => AurixColors.success,
        SafetyLevel.askFirst => AurixColors.warning,
        SafetyLevel.blocked => AurixColors.danger,
      };

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final level in SafetyLevel.values) ...[
          Expanded(
            child: Opacity(
              opacity: kind.allows(level) ? 1 : 0.35,
              child: GestureDetector(
                key: Key('level-${kind.name}-${level.name}'),
                behavior: HitTestBehavior.opaque,
                onTap: kind.allows(level)
                    ? () {
                        HapticFeedback.selectionClick();
                        onChanged(level);
                      }
                    : null,
                child: AnimatedContainer(
                  duration: AurixDurations.normal,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AurixRadius.sm),
                    color: level == value
                        ? _color(level).withValues(alpha: 0.18)
                        : AurixColors.surfaceHigh,
                    border: Border.all(
                      color:
                          level == value ? _color(level) : AurixColors.outline,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (!kind.allows(level))
                        const Padding(
                          padding: EdgeInsets.only(right: 4),
                          child: Icon(Icons.lock, size: 12),
                        ),
                      Flexible(
                        child: Text(
                          level.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.labelMedium?.copyWith(
                                    color: level == value
                                        ? _color(level)
                                        : AurixColors.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (level != SafetyLevel.values.last) const SizedBox(width: 6),
        ],
      ],
    );
  }
}
