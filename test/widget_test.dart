import 'package:aurix/app/app.dart';
import 'package:aurix/app/build_info.dart';
import 'package:aurix/app/theme/aurix_theme.dart';
import 'package:aurix/features/home/home_screen.dart';
import 'package:aurix/features/splash/splash_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Splash shows the AURIX name, then opens Home', (tester) async {
    await tester.pumpWidget(
      const AurixApp(splashDuration: Duration(milliseconds: 1200)),
    );

    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text('AURIX'), findsWidgets);
    expect(find.text('Your Personal AI Life Assistant'), findsOneWidget);

    // Splash time passes, then the fade to Home finishes.
    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byKey(const Key('home-screen')), findsOneWidget);
    expect(find.byType(SplashScreen), findsNothing);
  });

  testWidgets('Home shows build progress and upcoming features',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AurixTheme.dark(), home: const HomeScreen()),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text("Hello, I'm AURIX"), findsOneWidget);
    expect(find.text('Development progress'), findsOneWidget);
    expect(
      find.text('Day ${BuildInfo.devDay} of ${BuildInfo.plannedDays}'),
      findsOneWidget,
    );
    expect(find.text('AI chat'), findsOneWidget);
  });

  testWidgets('Tapping a feature tile says when it arrives', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AurixTheme.dark(), home: const HomeScreen()),
    );
    await tester.pump(const Duration(milliseconds: 200));

    final tile = find.text('AI chat');
    await tester.ensureVisible(tile);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(tile);
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('AI chat arrives in Days 8–15.'), findsOneWidget);
  });
}
