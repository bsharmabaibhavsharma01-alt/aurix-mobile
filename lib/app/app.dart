import 'package:flutter/material.dart';

import '../features/home/home_screen.dart';
import '../features/splash/splash_screen.dart';
import 'theme/aurix_theme.dart';

/// Root widget: dark AURIX theme, animated splash, then Home.
class AurixApp extends StatelessWidget {
  const AurixApp({
    super.key,
    this.splashDuration = const Duration(milliseconds: 2600),
  });

  /// How long the animated splash stays before Home opens.
  final Duration splashDuration;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AURIX',
      debugShowCheckedModeBanner: false,
      theme: AurixTheme.dark(),
      darkTheme: AurixTheme.dark(),
      themeMode: ThemeMode.dark,
      home: SplashScreen(
        duration: splashDuration,
        next: const HomeScreen(),
      ),
    );
  }
}
