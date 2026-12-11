import 'package:flutter/material.dart';

import '../../app/theme/aurix_colors.dart';
import '../design/aurix_tokens.dart';

/// Section title with an optional small line under it.
class AurixSectionHeader extends StatelessWidget {
  const AurixSectionHeader({super.key, required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: textTheme.titleLarge),
        if (subtitle != null) ...[
          const SizedBox(height: AurixSpacing.xs),
          Text(
            subtitle!,
            style: textTheme.bodyMedium?.copyWith(
              color: AurixColors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}
