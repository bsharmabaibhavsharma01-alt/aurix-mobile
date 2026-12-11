import 'package:aurix/app/theme/aurix_theme.dart';
import 'package:aurix/core/widgets/aurix_badge.dart';
import 'package:aurix/core/widgets/aurix_button.dart';
import 'package:aurix/core/widgets/aurix_text_field.dart';
import 'package:aurix/features/design_system/design_system_screen.dart';
import 'package:aurix/features/home/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child) => MaterialApp(
      theme: AurixTheme.dark(),
      home: Scaffold(body: Center(child: child)),
    );

void main() {
  testWidgets('Button runs its action when tapped', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _wrap(AurixButton(label: 'Go', onPressed: () => taps++)),
    );
    await tester.tap(find.text('Go'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(taps, 1);
  });

  testWidgets('Disabled and loading buttons ignore taps', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _wrap(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AurixButton(label: 'Off', onPressed: null),
            AurixButton(label: 'Busy', loading: true, onPressed: () => taps++),
          ],
        ),
      ),
    );
    await tester.tap(find.text('Off'), warnIfMissed: false);
    await tester.tap(find.text('Busy'), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 200));
    expect(taps, 0);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('Text field accepts typing', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _wrap(AurixTextField(controller: controller, label: 'Message')),
    );
    await tester.enterText(find.byType(TextField), 'Namaste AURIX');
    expect(controller.text, 'Namaste AURIX');
  });

  testWidgets('Badge shows its label', (tester) async {
    await tester.pumpWidget(
      _wrap(const AurixBadge(label: 'Done', tone: AurixTone.success)),
    );
    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('Home opens the design system screen', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AurixTheme.dark(), home: const HomeScreen()),
    );
    await tester.pump(const Duration(milliseconds: 200));

    final button = find.text('View the design system');
    await tester.scrollUntilVisible(button, 120);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));

    expect(
      find.byType(DesignSystemScreen, skipOffstage: false),
      findsOneWidget,
    );
    expect(find.text('Colours', skipOffstage: false), findsOneWidget);
  });
}
