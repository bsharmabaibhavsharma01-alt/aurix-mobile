import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import 'safety.dart';

/// Runs an action through the safety gate from a screen: asks with a dialog
/// when the action is "Ask first", and explains when it is blocked.
/// Returns true when the action may go ahead.
Future<bool> gateAction(
  BuildContext context,
  WidgetRef ref,
  ActionKind kind, {
  required String title,
  required String detail,
  String confirmLabel = 'Yes, do it',
  bool danger = true,
}) async {
  final decision = await ref.read(safetyProvider.notifier).check(
        kind,
        detail: title,
        ask: (_, __) async =>
            await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                backgroundColor: AurixColors.surfaceHigh,
                icon:
                    const Icon(Icons.shield_outlined, color: AurixColors.cyan),
                title: Text(title),
                content: Text(detail),
                actions: [
                  TextButton(
                    key: const Key('gate-cancel'),
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel'),
                  ),
                  TextButton(
                    key: const Key('gate-confirm'),
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(
                      confirmLabel,
                      style: TextStyle(
                        color: danger ? AurixColors.danger : AurixColors.cyan,
                      ),
                    ),
                  ),
                ],
              ),
            ) ??
            false,
      );
  if (decision == GateDecision.blocked && context.mounted) {
    final stop = ref.read(safetyProvider).emergencyStop;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            stop
                ? 'Emergency stop is on. Turn it off in Settings → Safety.'
                : '"${kind.label}" is blocked in Settings → Safety.',
          ),
        ),
      );
  }
  return passed(decision);
}
