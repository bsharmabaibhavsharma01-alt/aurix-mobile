import 'package:aurix/features/design_system/design_system_screen.dart';
import 'package:aurix/features/home/home_screen.dart';
import 'package:aurix/features/more/more_screen.dart';
import 'package:aurix/features/shell/aurix_tab_bar.dart';
import 'package:aurix/features/study/study_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';

int _selectedTab(WidgetTester tester) =>
    tester.widget<AurixTabBar>(find.byType(AurixTabBar)).currentIndex;

void main() {
  testWidgets('App opens on Home with five tabs', (tester) async {
    await pumpAurixApp(tester);
    expect(find.byKey(const Key('home-screen')), findsOneWidget);
    for (final tab in aurixTabs) {
      expect(find.byKey(Key('tab-${tab.id}')), findsOneWidget);
    }
    expect(_selectedTab(tester), 0);
  });

  testWidgets('Each tab opens its screen', (tester) async {
    await pumpAurixApp(tester);
    const screens = {
      'chat': 'screen-chat',
      'planner': 'screen-planner',
      'study': 'screen-study',
      'more': 'screen-more',
    };
    var index = 1;
    for (final entry in screens.entries) {
      await tester.tap(find.byKey(Key('tab-${entry.key}')));
      await settle(tester);
      expect(find.byKey(Key(entry.value)), findsOneWidget);
      expect(_selectedTab(tester), index);
      index++;
    }
  });

  testWidgets('Back on another tab returns to Home', (tester) async {
    await pumpAurixApp(tester);
    await tester.tap(find.byKey(const Key('tab-study')));
    await settle(tester);
    expect(_selectedTab(tester), 3);

    await pressBack(tester);
    expect(_selectedTab(tester), 0);
  });

  testWidgets('Back on Home asks once more before closing', (tester) async {
    await pumpAurixApp(tester);
    await pressBack(tester);
    expect(find.text('Press back again to close AURIX'), findsWidgets);
    expect(find.byKey(const Key('home-screen')), findsOneWidget);
  });

  testWidgets('More opens the design system, and back returns', (tester) async {
    await pumpAurixApp(tester);
    await tester.tap(find.byKey(const Key('tab-more')));
    await settle(tester);
    await scrollTo(tester, find.byKey(const Key('more-design')));
    await tester.tap(find.byKey(const Key('more-design')));
    await settle(tester);
    expect(find.byType(DesignSystemScreen), findsOneWidget);

    await pressBack(tester);
    expect(find.byType(DesignSystemScreen), findsNothing);
    expect(_selectedTab(tester), 4);
  });

  testWidgets('Smart home says it comes after V1', (tester) async {
    await pumpAurixApp(tester);
    await tester.tap(find.byKey(const Key('tab-more')));
    await settle(tester);
    await scrollTo(tester, find.byKey(const Key('more-home')));
    await tester.tap(find.byKey(const Key('more-home')));
    await tester.pump();
    expect(find.text('Smart home arrives in after V1.'), findsOneWidget);
  });

  testWidgets('More opens Goals and habits', (tester) async {
    await pumpAurixApp(tester);
    await tester.tap(find.byKey(const Key('tab-more')));
    await settle(tester);
    await scrollTo(
      tester,
      find.byKey(const Key('more-goals')),
      scrollable: find
          .descendant(
            of: find.byKey(const Key('screen-more')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.byKey(const Key('more-goals')));
    await settle(tester);
    expect(find.byKey(const Key('screen-goals')), findsOneWidget);
  });

  testWidgets('More opens Files and documents', (tester) async {
    await pumpAurixApp(tester);
    await tester.tap(find.byKey(const Key('tab-more')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('more-files')));
    await settle(tester);
    expect(find.byKey(const Key('screen-docs')), findsOneWidget);
  });

  testWidgets('Home quick actions switch tabs', (tester) async {
    await pumpAurixApp(tester);
    await tester.tap(find.byKey(const Key('quick-chat')));
    await settle(tester);
    expect(_selectedTab(tester), 1);

    await tester.tap(find.byKey(const Key('tab-home')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('quick-study')));
    await settle(tester);
    expect(_selectedTab(tester), 3);
  });

  testWidgets('Today card opens the Planner tab', (tester) async {
    await pumpAurixApp(tester);
    await scrollTo(tester, find.byKey(const Key('today-open-planner')));
    await tester.tap(find.byKey(const Key('today-open-planner')));
    await settle(tester);
    expect(_selectedTab(tester), 2);
  });

  testWidgets('Back closes a screen opened on top instead of closing the app',
      (tester) async {
    // Record platform calls, to see whether the app asked Android to close.
    final platformCalls = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      platformCalls.add(call.method);
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await pumpAurixApp(tester);
    final studyIndex = aurixTabs.indexWhere((t) => t.id == 'study');
    await tester.tap(find.byKey(const Key('tab-study')));
    await settle(tester);

    // Study decks, quizzes and documents open like this.
    final root = tester.state<NavigatorState>(find.byType(Navigator).first);
    root.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(key: Key('pushed-page')),
      ),
    );
    await settle(tester);
    expect(find.byKey(const Key('pushed-page')), findsOneWidget);

    await pressBack(tester);
    expect(find.byKey(const Key('pushed-page')), findsNothing);
    expect(_selectedTab(tester), studyIndex);
    expect(platformCalls, isNot(contains('SystemNavigator.pop')));

    // Back again from the Study tab goes Home, still without closing.
    await pressBack(tester);
    expect(_selectedTab(tester), 0);
    expect(platformCalls, isNot(contains('SystemNavigator.pop')));
  });

  testWidgets('Android is always told AURIX handles back itself',
      (tester) async {
    // With the fingerprint lock the app runs in a FlutterFragmentActivity.
    // There, one "false" here makes Android close the app on back.
    final handlesBack = <Object?>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
        handlesBack.add(call.arguments);
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await pumpAurixApp(tester);
    for (final tab in ['tab-study', 'tab-home', 'tab-planner', 'tab-chat']) {
      await tester.tap(find.byKey(Key(tab)));
      await settle(tester);
      await pressBack(tester);
    }
    expect(handlesBack, isNotEmpty);
    expect(handlesBack, everyElement(isTrue));
    expect(_selectedTab(tester), 0);
  });

  testWidgets('The page changes with the tab: old tabs fade out fully',
      (tester) async {
    double opacityOf(Type screen) {
      final fades = tester.widgetList<FadeTransition>(find.ancestor(
        of: find.byType(screen, skipOffstage: false),
        matching: find.byType(FadeTransition),
      ));
      return fades.fold(1.0, (o, f) => o * f.opacity.value);
    }

    await pumpAurixApp(tester);
    // Home → Study → More → Home → Study, as in the phone video.
    await tester.tap(find.byKey(const Key('tab-study')));
    await settle(tester);
    expect(opacityOf(StudyScreen), 1);
    expect(opacityOf(HomeScreen), 0);

    await tester.tap(find.byKey(const Key('tab-more')));
    await settle(tester);
    expect(opacityOf(MoreScreen), 1);
    expect(opacityOf(StudyScreen), 0);

    await tester.tap(find.byKey(const Key('tab-home')));
    await settle(tester);
    expect(opacityOf(HomeScreen), 1);
    expect(opacityOf(MoreScreen), 0);
    expect(opacityOf(StudyScreen), 0);

    await tester.tap(find.byKey(const Key('tab-study')));
    await settle(tester);
    expect(opacityOf(StudyScreen), 1);
    expect(opacityOf(MoreScreen), 0);
    expect(opacityOf(HomeScreen), 0);
  });
}
