import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/phone/app_shortcuts.dart';
import '../features/security/lock_gate.dart';
import 'back_button.dart';
import 'router.dart';
import 'theme/aurix_theme.dart';

/// Root widget: dark AURIX theme and the router (splash, then tabs).
/// Must sit inside a ProviderScope (see main.dart).
class AurixApp extends ConsumerStatefulWidget {
  const AurixApp({super.key});

  @override
  ConsumerState<AurixApp> createState() => _AurixAppState();
}

class _AurixAppState extends ConsumerState<AurixApp> {
  @override
  void initState() {
    super.initState();
    // Long-press shortcuts on the app icon open a screen directly.
    ref.read(appShortcutsProvider).start((route) {
      final router = ref.read(routerProvider);
      if (route == AurixRoutes.voice) {
        router.push(route);
      } else {
        router.go(route);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'AURIX',
      debugShowCheckedModeBanner: false,
      theme: AurixTheme.dark(),
      darkTheme: AurixTheme.dark(),
      themeMode: ThemeMode.dark,
      // The router's parts are passed one by one (not routerConfig) so the
      // app can use its own back button handling; see back_button.dart.
      routeInformationProvider: router.routeInformationProvider,
      routeInformationParser: router.routeInformationParser,
      routerDelegate: router.routerDelegate,
      backButtonDispatcher: ref.watch(backButtonDispatcherProvider),
      // Respect the phone's text size, up to 1.4x, so screens never break.
      // App lock (when on) sits over everything.
      builder: (context, child) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.4,
        child: LockGate(child: child!),
      ),
    );
  }
}
