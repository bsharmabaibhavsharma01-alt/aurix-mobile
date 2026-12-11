import 'package:flutter/material.dart';

import '../../core/design/aurix_tokens.dart';

/// Shows the selected tab and fades/slides between tabs, while keeping every
/// visited tab alive (scroll position and history stay as you left them).
/// Hidden tabs stop their animations to save battery.
class AnimatedBranchContainer extends StatelessWidget {
  const AnimatedBranchContainer({
    super.key,
    required this.currentIndex,
    required this.children,
  });

  final int currentIndex;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        for (var i = 0; i < children.length; i++)
          Positioned.fill(
            child: _Branch(active: i == currentIndex, child: children[i]),
          ),
      ],
    );
  }
}

class _Branch extends StatelessWidget {
  const _Branch({required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !active,
      child: ExcludeSemantics(
        excluding: !active,
        // The fade must run outside TickerMode: a hidden tab's clock is
        // stopped, and a stopped fade left the old tab painted on top of
        // the new one (the tab bar changed but the page did not).
        child: AnimatedOpacity(
          opacity: active ? 1 : 0,
          duration: AurixDurations.normal,
          curve: Curves.easeOut,
          child: AnimatedSlide(
            offset: active ? Offset.zero : const Offset(0, 0.02),
            duration: AurixDurations.normal,
            curve: Curves.easeOut,
            child: TickerMode(enabled: active, child: child),
          ),
        ),
      ),
    );
  }
}
