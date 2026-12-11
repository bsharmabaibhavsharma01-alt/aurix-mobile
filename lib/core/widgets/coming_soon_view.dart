import 'package:flutter/material.dart';

import '../../app/theme/aurix_colors.dart';
import '../design/aurix_tokens.dart';
import 'aurix_background.dart';
import 'aurix_badge.dart';
import 'aurix_icon_badge.dart';

/// Placeholder for a tab whose feature is still on the roadmap.
class ComingSoonView extends StatelessWidget {
  const ComingSoonView({
    super.key,
    required this.title,
    required this.icon,
    required this.description,
    required this.arrives,
  });

  final String title;
  final IconData icon;
  final String description;
  final String arrives;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: AurixBackground(
        child: SafeArea(
          bottom: false,
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AurixSpacing.xxl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AurixIconBadge(icon: icon, size: 72),
                  const SizedBox(height: AurixSpacing.xxl),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: textTheme.headlineSmall,
                  ),
                  const SizedBox(height: AurixSpacing.md),
                  Text(
                    description,
                    textAlign: TextAlign.center,
                    style: textTheme.bodyLarge?.copyWith(
                      color: AurixColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AurixSpacing.xl),
                  AurixBadge(label: 'Arrives: $arrives'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
