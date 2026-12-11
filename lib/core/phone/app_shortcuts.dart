import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quick_actions/quick_actions.dart';

/// Long-press on the AURIX icon: Talk, Ask, Planner, Focus.
abstract interface class AppShortcuts {
  /// Registers the shortcuts; [onOpen] gets the route to open.
  Future<void> start(void Function(String route) onOpen);
}

/// Shortcut id → route (and title shown on the phone).
const appShortcutRoutes = {
  'talk': ('/voice', 'Talk to AURIX'),
  'chat': ('/chat', 'Ask AURIX'),
  'planner': ('/planner', 'Planner'),
  'focus': ('/study', 'Study and focus'),
};

class DeviceAppShortcuts implements AppShortcuts {
  @override
  Future<void> start(void Function(String route) onOpen) async {
    const actions = QuickActions();
    try {
      await actions.initialize((type) {
        final entry = appShortcutRoutes[type];
        if (entry != null) onOpen(entry.$1);
      });
      await actions.setShortcutItems([
        for (final e in appShortcutRoutes.entries)
          ShortcutItem(type: e.key, localizedTitle: e.value.$2),
      ]);
    } catch (e) {
      // Not available (tests, or an unusual launcher): no shortcuts.
      debugPrint('App shortcuts not set: $e');
    }
  }
}

final appShortcutsProvider =
    Provider<AppShortcuts>((ref) => DeviceAppShortcuts());
