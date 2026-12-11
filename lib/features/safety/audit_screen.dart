import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/safety/safety.dart';
import '../../core/widgets/aurix_background.dart';
import '../chat/chat_controller.dart';
import '../chat/conversations_screen.dart';

/// Plain words for an audit entry's action name.
String auditActionLabel(String action) {
  for (final kind in ActionKind.values) {
    if (kind.name == action) return kind.label;
  }
  return switch (action) {
    'emergencyStop' => 'Emergency stop',
    'policy' => 'Safety setting',
    'audit' => 'Audit log',
    _ => action,
  };
}

/// Every action AURIX checked, newest first.
class AuditScreen extends ConsumerWidget {
  const AuditScreen({super.key});

  Color _color(String decision) => switch (decision) {
        'allowed' || 'approved' || 'off' => AurixColors.success,
        'declined' || 'changed' || 'reset' || 'cleared' => AurixColors.warning,
        _ => AurixColors.danger,
      };

  Future<void> _clear(BuildContext context, WidgetRef ref) async {
    final log = ref.read(auditLogProvider);
    await log.clear();
    await log.add(
      AuditRecord(
        at: ref.read(safetyClockProvider)(),
        action: 'audit',
        level: '-',
        decision: 'cleared',
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records = ref.watch(auditRecordsProvider);
    final now = ref.watch(clockProvider)();
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      key: const Key('screen-audit'),
      appBar: AppBar(
        backgroundColor: AurixColors.background,
        surfaceTintColor: Colors.transparent,
        title: const Text('Audit log'),
        actions: [
          IconButton(
            key: const Key('audit-clear'),
            tooltip: 'Clear log',
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: () => _clear(context, ref),
          ),
        ],
      ),
      body: AurixBackground(
        child: records.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Could not open the log: $e')),
          data: (list) => list.isEmpty
              ? Center(
                  child: Text(
                    'Nothing logged yet.',
                    key: const Key('audit-empty'),
                    style: textTheme.bodyLarge?.copyWith(
                      color: AurixColors.textSecondary,
                    ),
                  ),
                )
              : ListView.separated(
                  key: const Key('audit-list'),
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  separatorBuilder: (_, __) =>
                      const Divider(height: 1, color: AurixColors.outline),
                  itemBuilder: (context, i) {
                    final r = list[i];
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            margin: const EdgeInsets.only(top: 5),
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _color(r.decision),
                            ),
                          ),
                          const SizedBox(width: AurixSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  auditActionLabel(r.action),
                                  style: textTheme.titleSmall,
                                ),
                                if (r.detail.isNotEmpty)
                                  Text(
                                    r.action == 'policy'
                                        ? auditActionLabel(r.detail)
                                        : r.detail,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: AurixColors.textSecondary,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                r.decision,
                                style: textTheme.labelMedium?.copyWith(
                                  color: _color(r.decision),
                                ),
                              ),
                              Text(
                                whenLabel(r.at, now),
                                style: textTheme.labelSmall?.copyWith(
                                  color: AurixColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}
