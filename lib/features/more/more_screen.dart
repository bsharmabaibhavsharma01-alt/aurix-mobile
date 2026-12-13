import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/widgets/aurix_background.dart';
import '../../core/widgets/aurix_badge.dart';
import '../../core/widgets/aurix_card.dart';
import '../../core/widgets/aurix_icon_badge.dart';

class _MoreItem {
  const _MoreItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.arrives,
    this.route,
  });

  final String id;
  final String title;
  final String subtitle;
  final IconData icon;

  /// When it is planned; null when it already works.
  final String? arrives;

  /// Where it opens, when it already works.
  final String? route;
}

const List<_MoreItem> _items = [
  _MoreItem(
    id: 'settings',
    title: 'Settings',
    subtitle: 'Language, AI keys, privacy and permissions',
    icon: Icons.settings_outlined,
    route: AurixRoutes.settings,
  ),
  _MoreItem(
    id: 'safety',
    title: 'Safety',
    subtitle: 'Emergency stop, action rules and audit log',
    icon: Icons.shield_outlined,
    route: AurixRoutes.safety,
  ),
  _MoreItem(
    id: 'memory',
    title: 'Memory',
    subtitle: 'What AURIX remembers about you',
    icon: Icons.psychology_outlined,
    route: AurixRoutes.memory,
  ),
  _MoreItem(
    id: 'history',
    title: 'Chat history',
    subtitle: 'Your saved, encrypted conversations',
    icon: Icons.history,
    route: AurixRoutes.chats,
  ),
  _MoreItem(
    id: 'files',
    title: 'Files and documents',
    subtitle: 'Ask about PDF, Word and text files',
    icon: Icons.description_outlined,
    route: AurixRoutes.docs,
  ),
  _MoreItem(
    id: 'research',
    title: 'Research and news',
    subtitle: 'Web answers and daily news summaries',
    icon: Icons.travel_explore,
    route: AurixRoutes.research,
  ),
  _MoreItem(
    id: 'agent',
    title: 'AI task agent',
    subtitle: 'Turn a goal into tasks, reminders and study steps',
    icon: Icons.auto_awesome,
    route: AurixRoutes.agent,
  ),
  _MoreItem(
    id: 'goals',
    title: 'Goals and productivity',
    subtitle: 'Track goals, habits and focus time',
    icon: Icons.flag_outlined,
    route: AurixRoutes.goals,
  ),
  _MoreItem(
    id: 'review',
    title: 'Weekly review',
    subtitle: 'Your last 7 days in numbers, and tips',
    icon: Icons.insights_outlined,
    route: AurixRoutes.review,
  ),
  _MoreItem(
    id: 'money',
    title: 'Money',
    subtitle: 'What you spent and earned, by month',
    icon: Icons.account_balance_wallet_outlined,
    route: AurixRoutes.money,
  ),
  _MoreItem(
    id: 'routines',
    title: 'Routines',
    subtitle: 'Morning, study and night steps in one tap',
    icon: Icons.playlist_play,
    route: AurixRoutes.routines,
  ),
  _MoreItem(
    id: 'whats-new',
    title: 'What\'s new',
    subtitle: 'Everything V2 added, and where to find it',
    icon: Icons.new_releases_outlined,
    route: AurixRoutes.whatsNew,
  ),
  _MoreItem(
    id: 'help',
    title: 'Help',
    subtitle: 'How to use each part of AURIX, with things to try',
    icon: Icons.help_outline,
    route: AurixRoutes.help,
  ),
  _MoreItem(
    id: 'design',
    title: 'Design system',
    subtitle: 'Colours, text, buttons and cards',
    icon: Icons.palette_outlined,
    route: AurixRoutes.design,
  ),
  _MoreItem(
    id: 'home',
    title: 'Smart home',
    subtitle: 'Lights, fans and plugs by voice',
    icon: Icons.home_outlined,
    arrives: 'V3',
  ),
];

/// More tab: everything that is not one of the four main tabs.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  void _open(BuildContext context, _MoreItem item) {
    final route = item.route;
    if (route != null) {
      context.push(route);
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('${item.title} arrives in ${item.arrives}.')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      key: const Key('screen-more'),
      body: AurixBackground(
        child: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.all(AurixSpacing.xl),
            children: [
              Text('More', style: textTheme.headlineMedium),
              const SizedBox(height: AurixSpacing.xs),
              Text(
                'Everything else AURIX can do, now and soon.',
                style: textTheme.bodyMedium?.copyWith(
                  color: AurixColors.textSecondary,
                ),
              ),
              const SizedBox(height: AurixSpacing.xl),
              for (final item in _items) ...[
                AurixCard(
                  key: Key('more-${item.id}'),
                  padding: const EdgeInsets.all(AurixSpacing.lg),
                  onTap: () => _open(context, item),
                  child: Row(
                    children: [
                      AurixIconBadge(icon: item.icon),
                      const SizedBox(width: AurixSpacing.lg),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(item.title, style: textTheme.titleMedium),
                            const SizedBox(height: 2),
                            Text(
                              item.subtitle,
                              style: textTheme.bodySmall?.copyWith(
                                color: AurixColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AurixSpacing.sm),
                      if (item.arrives != null)
                        AurixBadge(label: item.arrives!, tone: AurixTone.accent)
                      else
                        const Icon(
                          Icons.chevron_right,
                          color: AurixColors.textSecondary,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AurixSpacing.md),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
