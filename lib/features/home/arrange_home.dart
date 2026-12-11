import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/settings/home_layout.dart';

/// A sheet to show, hide and move the cards on Home.
Future<void> showArrangeHome(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AurixColors.surface,
      builder: (_) => const _ArrangeSheet(),
    );

class _ArrangeSheet extends ConsumerWidget {
  const _ArrangeSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layout = ref.watch(homeLayoutProvider);
    final ctrl = ref.read(homeLayoutProvider.notifier);
    final textTheme = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        key: const Key('arrange-home'),
        padding: const EdgeInsets.all(AurixSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                    child: Text('Arrange Home', style: textTheme.titleLarge)),
                TextButton(
                  key: const Key('arrange-reset'),
                  onPressed: ctrl.reset,
                  child: const Text('Reset'),
                ),
              ],
            ),
            Text(
              'Switch cards on or off and move them up or down.',
              style: textTheme.bodySmall
                  ?.copyWith(color: AurixColors.textSecondary),
            ),
            const SizedBox(height: AurixSpacing.sm),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (var i = 0; i < layout.order.length; i++)
                    Material(
                      type: MaterialType.transparency,
                      child: ListTile(
                        key: Key('arrange-${layout.order[i].name}'),
                        contentPadding: EdgeInsets.zero,
                        leading: Switch(
                          key: Key('arrange-show-${layout.order[i].name}'),
                          activeThumbColor: AurixColors.cyan,
                          value: !layout.hidden.contains(layout.order[i]),
                          onChanged: (v) => ctrl.setShown(layout.order[i], v),
                        ),
                        title: Text(layout.order[i].label),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              key: Key('arrange-up-${layout.order[i].name}'),
                              tooltip: 'Move up',
                              icon: const Icon(Icons.arrow_upward, size: 18),
                              onPressed: i == 0
                                  ? null
                                  : () => ctrl.move(layout.order[i], -1),
                            ),
                            IconButton(
                              key:
                                  Key('arrange-down-${layout.order[i].name}'),
                              tooltip: 'Move down',
                              icon:
                                  const Icon(Icons.arrow_downward, size: 18),
                              onPressed: i == layout.order.length - 1
                                  ? null
                                  : () => ctrl.move(layout.order[i], 1),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
