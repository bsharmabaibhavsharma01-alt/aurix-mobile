import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/diagnostics/problem_log.dart';
import '../../core/phone/phone_actions.dart';
import '../../core/widgets/aurix_background.dart';

/// Settings → Problem log: errors AURIX recorded on this phone, to send
/// with a phone test report.
class ProblemsScreen extends ConsumerWidget {
  const ProblemsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final log = ref.watch(problemLogProvider);
    final textTheme = Theme.of(context).textTheme;
    return ValueListenableBuilder<int>(
      valueListenable: log.changes,
      builder: (context, _, __) {
        final problems = log.all();
        return Scaffold(
          key: const Key('screen-problems'),
          appBar: AppBar(
            backgroundColor: AurixColors.background,
            surfaceTintColor: Colors.transparent,
            title: const Text('Problem log'),
            actions: [
              IconButton(
                key: const Key('problems-share'),
                tooltip: 'Send the report',
                icon: const Icon(Icons.ios_share),
                onPressed: () => shareSafely(
                  context,
                  ref,
                  log.report(),
                  subject: 'AURIX problem report',
                ),
              ),
              IconButton(
                key: const Key('problems-clear'),
                tooltip: 'Clear',
                icon: const Icon(Icons.delete_sweep_outlined),
                onPressed: problems.isEmpty ? null : log.clear,
              ),
            ],
          ),
          body: AurixBackground(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'If something breaks, AURIX notes it here (only on this '
                  'phone). Send the report with any app when you test.',
                  style: textTheme.bodySmall
                      ?.copyWith(color: AurixColors.textSecondary),
                ),
                const SizedBox(height: AurixSpacing.md),
                if (problems.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: AurixSpacing.xl),
                    child: Text(
                      'No problems recorded. 🎉',
                      key: const Key('problems-empty'),
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium,
                    ),
                  ),
                for (final p in problems)
                  Card(
                    color: AurixColors.surface,
                    margin: const EdgeInsets.only(bottom: AurixSpacing.sm),
                    child: Padding(
                      padding: const EdgeInsets.all(AurixSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${MaterialLocalizations.of(context).formatShortDate(p.at)}, '
                            '${TimeOfDay.fromDateTime(p.at).format(context)}',
                            style: textTheme.labelSmall?.copyWith(
                              color: AurixColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(p.message, style: textTheme.bodyMedium),
                          if (p.where.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              p.where,
                              style: textTheme.bodySmall?.copyWith(
                                color: AurixColors.textSecondary,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
