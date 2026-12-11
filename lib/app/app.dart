import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router.dart';
import 'theme/aurix_theme.dart';

/// Root widget: dark AURIX theme and the router (splash, then tabs).
/// Must sit inside a ProviderScope (see main.dart).
class AurixApp extends ConsumerWidget {
  const AurixApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'AURIX',
      debugShowCheckedModeBanner: false,
      theme: AurixTheme.dark(),
      darkTheme: AurixTheme.dark(),
      themeMode: ThemeMode.dark,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
