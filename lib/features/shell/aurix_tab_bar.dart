import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';

/// One tab in the bottom bar.
class AurixTab {
  const AurixTab({
    required this.id,
    required this.label,
    required this.icon,
    required this.activeIcon,
  });

  final String id;
  final String label;
  final IconData icon;
  final IconData activeIcon;
}

/// Tabs in order; the router's branches follow the same order.
const List<AurixTab> aurixTabs = [
  AurixTab(
    id: 'home',
    label: 'Home',
    icon: Icons.home_outlined,
    activeIcon: Icons.home,
  ),
  AurixTab(
    id: 'chat',
    label: 'Chat',
    icon: Icons.chat_bubble_outline,
    activeIcon: Icons.chat_bubble,
  ),
  AurixTab(
    id: 'planner',
    label: 'Planner',
    icon: Icons.calendar_today_outlined,
    activeIcon: Icons.calendar_today,
  ),
  AurixTab(
    id: 'study',
    label: 'Study',
    icon: Icons.school_outlined,
    activeIcon: Icons.school,
  ),
  AurixTab(
    id: 'more',
    label: 'More',
    icon: Icons.grid_view_outlined,
    activeIcon: Icons.grid_view,
  ),
];

/// Dark bottom bar; the selected tab glows neon cyan with a pill behind it.
class AurixTabBar extends StatelessWidget {
  const AurixTabBar({
    super.key,
    required this.currentIndex,
    required this.onSelect,
  });

  final int currentIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return DecoratedBox(
      key: const Key('tab-bar'),
      decoration: BoxDecoration(
        color: AurixColors.surface.withValues(alpha: 0.97),
        border: const Border(top: BorderSide(color: AurixColors.outline)),
        boxShadow: [
          BoxShadow(
            color: AurixColors.purple.withValues(alpha: 0.12),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.only(
          left: AurixSpacing.sm,
          right: AurixSpacing.sm,
          top: AurixSpacing.sm,
          bottom: AurixSpacing.sm + bottomInset,
        ),
        child: Row(
          children: [
            for (var i = 0; i < aurixTabs.length; i++)
              Expanded(
                child: _TabButton(
                  tab: aurixTabs[i],
                  selected: i == currentIndex,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onSelect(i);
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  final AurixTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AurixColors.cyan : AurixColors.textSecondary;
    return Semantics(
      button: true,
      selected: selected,
      label: tab.label,
      child: InkWell(
        key: Key('tab-${tab.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(AurixRadius.md),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AurixSpacing.xs),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: AurixDurations.normal,
                curve: Curves.easeOut,
                width: selected ? 56 : 40,
                height: 32,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AurixRadius.pill),
                  color: selected
                      ? AurixColors.cyan.withValues(alpha: 0.14)
                      : Colors.transparent,
                  boxShadow: selected
                      ? AurixShadows.glow(AurixColors.cyan, strength: 0.7)
                      : null,
                ),
                child: Icon(
                  selected ? tab.activeIcon : tab.icon,
                  color: color,
                  size: 22,
                ),
              ),
              const SizedBox(height: AurixSpacing.xs),
              ExcludeSemantics(
                child: Text(
                  tab.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: color,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
