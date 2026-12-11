import 'package:aurix/app/app.dart';
import 'package:aurix/app/router.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Starts the full app with a short splash and waits until Home is showing.
Future<void> pumpAurixApp(WidgetTester tester) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        splashDurationProvider.overrideWithValue(
          const Duration(milliseconds: 100),
        ),
      ],
      child: const AurixApp(),
    ),
  );
  await tester.pump(const Duration(milliseconds: 150));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 100));
  // Home's entrance animation.
  await tester.pump(const Duration(milliseconds: 600));
}

/// Lets screen changes and animations finish (the app has looping
/// animations, so pumpAndSettle would never finish).
Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
}

/// Presses the Android back button.
Future<void> pressBack(WidgetTester tester) async {
  final message = const JSONMethodCodec().encodeMethodCall(
    const MethodCall('popRoute'),
  );
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/navigation',
    message,
    (_) {},
  );
  await settle(tester);
}
