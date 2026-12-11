import 'package:aurix/app/build_info.dart';
import 'package:aurix/app/theme/aurix_theme.dart';
import 'package:aurix/features/home/home_screen.dart';
import 'package:aurix/features/splash/splash_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

void main() {
  testWidgets('Splash shows the AURIX name, then opens Home', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AurixTheme.dark(),
        home: SplashScreen(
          duration: const Duration(milliseconds: 1200),
          onFinished: () {},
        ),
      ),
    );
    expect(find.text('AURIX'), findsWidgets);
    expect(find.text('Your Personal AI Life Assistant'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1300));

    await pumpAurixApp(tester);
    expect(find.byKey(const Key('home-screen')), findsOneWidget);
    expect(find.byType(SplashScreen), findsNothing);
  });

  testWidgets('Home greets by time of day and shows progress',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AurixTheme.dark(),
        home: HomeScreen(clock: () => DateTime(2026, 12, 11, 9, 5)),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Good morning'), findsOneWidget);
    expect(find.text('Friday, 11 December'), findsOneWidget);
    expect(find.text('9:05 AM'), findsOneWidget);
    expect(find.byKey(const Key('home-today')), findsOneWidget);
    expect(
      find.text('Day ${BuildInfo.devDay} of ${BuildInfo.plannedDays}'),
      findsOneWidget,
    );
  });

  testWidgets('Tapping a feature tile says when it arrives', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AurixTheme.dark(), home: const HomeScreen()),
    );
    await tester.pump(const Duration(milliseconds: 200));

    final tile = find.text('AI chat');
    await tester.scrollUntilVisible(tile, 150);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(tile);
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('AI chat arrives in Days 8–15.'), findsOneWidget);
  });

  testWidgets('Pull down on Home refreshes it', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AurixTheme.dark(), home: const HomeScreen()),
    );
    await tester.pump(const Duration(seconds: 1));

    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, 300),
      1000,
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Home updated'), findsOneWidget);
  });

  testWidgets('Home skips the entrance animation when animations are off',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AurixTheme.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: const HomeScreen(),
      ),
    );
    await tester.pump();

    final opacity = tester.widget<Opacity>(
      find
          .ancestor(
            of: find.byKey(const Key('home-greeting')),
            matching: find.byType(Opacity),
          )
          .first,
    );
    expect(opacity.opacity, 1);
  });
}
