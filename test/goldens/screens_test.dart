@Tags(['golden'])
library;

import 'dart:convert';

import 'package:aurix/app/theme/aurix_theme.dart';
import 'package:aurix/features/design_system/design_system_screen.dart';
import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/security/secret_store.dart';
import 'package:aurix/features/chat/chat_controller.dart';
import 'package:aurix/features/chat/chat_message.dart';
import 'package:aurix/features/chat/chat_repository.dart';
import 'package:aurix/features/chat/chat_screen.dart';
import 'package:aurix/features/chat/conversations_screen.dart';
import 'package:aurix/features/home/home_screen.dart';
import 'package:aurix/features/safety/safety_screen.dart';
import 'package:aurix/features/settings/settings_screen.dart';
import 'package:aurix/features/splash/splash_screen.dart';
import 'package:aurix/features/welcome/welcome_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/fake_ai.dart';

const _sampleAnswer = '''Here is a simple plan for today, Baibhav:

## Morning
1. **Geography:** Climate and Soil, 45 minutes
2. Quick revision of *Water Resources*

## Evening
- Computer Applications: practise `for` loops
- 20 minutes of past papers

> Small steps every day beat one big push.''';

// Screenshots of each screen at phone sizes that cover the OPPO phones and
// the iPhone 16 Pro. CI runs these with --update-goldens and sends the
// images back for review (see .github/workflows/build.yml).

class _Device {
  const _Device(this.name, this.size,
      {required this.top, required this.bottom});

  final String name;

  /// Screen size in logical pixels.
  final Size size;

  /// Status bar / camera cut-out and home-indicator space.
  final double top;
  final double bottom;
}

const _devices = <_Device>[
  _Device('small_360x800', Size(360, 800), top: 32, bottom: 24),
  _Device('medium_393x852', Size(393, 852), top: 36, bottom: 24),
  _Device('iphone16pro_402x874', Size(402, 874), top: 62, bottom: 34),
  _Device('large_412x915', Size(412, 915), top: 36, bottom: 24),
];

/// Loads every font in the app's font manifest (Orbitron, Inter and the
/// Material icons) so screenshots show real text instead of boxes.
Future<void> _loadAppFonts() async {
  final manifest = json.decode(
    await rootBundle.loadString('FontManifest.json'),
  ) as List<dynamic>;
  for (final family in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(family['family'] as String);
    final fonts =
        (family['fonts'] as List<dynamic>).cast<Map<String, dynamic>>();
    for (final font in fonts) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

void _useDevice(WidgetTester tester, _Device device) {
  const ratio = 2.0;
  final padding = FakeViewPadding(
    top: device.top * ratio,
    bottom: device.bottom * ratio,
  );
  tester.view.devicePixelRatio = ratio;
  tester.view.physicalSize = device.size * ratio;
  tester.view.padding = padding;
  tester.view.viewPadding = padding;
  addTearDown(tester.view.reset);
}

void main() {
  setUpAll(_loadAppFonts);

  for (final device in _devices) {
    testWidgets('Splash screen on ${device.name}', (tester) async {
      _useDevice(tester, device);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AurixTheme.dark(),
          home: SplashScreen(
            duration: const Duration(hours: 1),
            onFinished: () {},
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 1700));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('screens/splash_${device.name}.png'),
      );
    });

    testWidgets('Home screen on ${device.name}', (tester) async {
      _useDevice(tester, device);
      await pumpScreen(
        tester,
        HomeScreen(clock: () => DateTime(2026, 12, 11, 9, 30)),
        prefs: {...onboardedPrefs, 'settings.name': 'Baibhav Sharma'},
      );
      await tester.pump(const Duration(milliseconds: 1000));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('screens/home_${device.name}.png'),
      );
    });

    testWidgets('Home with tab bar on ${device.name}', (tester) async {
      _useDevice(tester, device);
      await pumpAurixApp(tester);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('screens/app_home_${device.name}.png'),
      );
    });

    testWidgets('More tab on ${device.name}', (tester) async {
      _useDevice(tester, device);
      await pumpAurixApp(tester);
      await tester.tap(find.byKey(const Key('tab-more')));
      await settle(tester);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('screens/app_more_${device.name}.png'),
      );
    });

    testWidgets('Design system on ${device.name}', (tester) async {
      _useDevice(tester, device);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AurixTheme.dark(),
          home: const DesignSystemScreen(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('screens/design_${device.name}.png'),
      );
    });

    testWidgets('Welcome screen on ${device.name}', (tester) async {
      _useDevice(tester, device);
      await pumpScreen(tester, WelcomeScreen(onDone: () {}), prefs: const {});
      await tester.pump(const Duration(milliseconds: 400));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('screens/welcome_${device.name}.png'),
      );
    });

    testWidgets('Settings screen on ${device.name}', (tester) async {
      _useDevice(tester, device);
      await pumpScreen(
        tester,
        const SettingsScreen(),
        prefs: {
          ...onboardedPrefs,
          'settings.name': 'Baibhav Sharma',
          'settings.language': 'hi',
        },
        secrets: MemorySecretStore({
          'ai.key.gemini': 'AIzaSyEXAMPLEONLY000000000AB12',
        }),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('screens/settings_${device.name}.png'),
      );
    });

    testWidgets('Home in Hindi on ${device.name}', (tester) async {
      _useDevice(tester, device);
      await pumpScreen(
        tester,
        HomeScreen(clock: () => DateTime(2026, 12, 11, 19, 30)),
        prefs: {
          ...onboardedPrefs,
          'settings.name': 'Baibhav',
          'settings.language': 'hi',
        },
      );
      await tester.pump(const Duration(milliseconds: 1000));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('screens/home_hindi_${device.name}.png'),
      );
    });

    testWidgets('Empty chat on ${device.name}', (tester) async {
      _useDevice(tester, device);
      await pumpScreen(
        tester,
        const ChatScreen(),
        prefs: {...onboardedPrefs, 'settings.name': 'Baibhav'},
      );
      await tester.pump(const Duration(milliseconds: 400));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('screens/chat_empty_${device.name}.png'),
      );
    });

    testWidgets('Chat conversation on ${device.name}', (tester) async {
      _useDevice(tester, device);
      await pumpScreen(
        tester,
        const ChatScreen(),
        prefs: {...onboardedPrefs, 'settings.name': 'Baibhav'},
        extra: [
          aiGatewayProvider.overrideWithValue(ScriptedGateway(_sampleAnswer)),
          clockProvider.overrideWithValue(() => DateTime(2026, 12, 11, 18, 5)),
        ],
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('suggestion-0')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('screens/chat_${device.name}.png'),
      );
    });

    testWidgets('Chat history on ${device.name}', (tester) async {
      _useDevice(tester, device);
      final repo = MemoryChatRepository();
      await tester.runAsync(() async {
        final base = DateTime(2026, 12, 11, 18);
        const chats = [
          ('Preboard study plan', 'Start with Geography: Climate and Soil…'),
          (
            'Explain GST in simple words',
            'GST is one tax on goods and services…'
          ),
          ('YouTube Shorts ideas', '1. Phone shortcut you did not know…'),
        ];
        for (var i = 0; i < chats.length; i++) {
          final at = base.subtract(Duration(hours: i * 20));
          await repo.createConversation('c$i', chats[i].$1, at);
          await repo.saveMessage(
            'c$i',
            ChatMessage(
              id: 'm$i',
              author: ChatAuthor.aurix,
              text: chats[i].$2,
              createdAt: at,
            ),
          );
        }
        await repo.setPinned('c2', true);
      });
      await pumpScreen(
        tester,
        const ConversationsScreen(),
        chats: repo,
        extra: [
          clockProvider.overrideWithValue(() => DateTime(2026, 12, 11, 20)),
        ],
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('screens/history_${device.name}.png'),
      );
    });

    testWidgets('Personality settings on ${device.name}', (tester) async {
      _useDevice(tester, device);
      await pumpScreen(
        tester,
        const SettingsScreen(),
        prefs: {
          ...onboardedPrefs,
          'persona.personality': 'mentor',
          'persona.language': 'hinglish',
        },
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.scrollUntilVisible(
        find.byKey(const Key('length-short')),
        300,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('settings-list')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pump(const Duration(milliseconds: 400));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('screens/personality_${device.name}.png'),
      );
    });

    testWidgets('Safety on ${device.name}', (tester) async {
      _useDevice(tester, device);
      await pumpScreen(
        tester,
        const SafetyScreen(),
        prefs: {...onboardedPrefs, 'safety.emergencyStop': true},
      );
      await tester.pump(const Duration(milliseconds: 400));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('screens/safety_${device.name}.png'),
      );
    });

    testWidgets('Home with large text on ${device.name}', (tester) async {
      _useDevice(tester, device);
      tester.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpAurixApp(tester);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('screens/app_home_large_text_${device.name}.png'),
      );
      expect(tester.takeException(), isNull);
    });
  }
}
