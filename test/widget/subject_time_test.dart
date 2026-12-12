import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/planner/planner.dart';
import 'package:aurix/core/study/flashcards.dart';
import 'package:aurix/features/chat/chat_controller.dart';
import 'package:aurix/features/chat/chat_screen.dart';
import 'package:aurix/features/review/review_screen.dart';
import 'package:aurix/features/study/focus_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/fake_ai.dart';

final now = DateTime(2026, 12, 14, 18);
const _exams =
    '[{"id":"e1","subject":"English","date":"2026-12-20T00:00:00.000"},'
    '{"id":"e2","subject":"Hindi","date":"2026-12-22T00:00:00.000"}]';
final _studied = {
  'study.minutes.2026-12-14': 75,
  'study.subjects.2026-12-14': '{"English":50,"Maths":25}',
};

void main() {
  testWidgets('Pick a subject in the focus timer, or type another',
      (tester) async {
    await pumpScreen(
      tester,
      const FocusScreen(),
      prefs: {...onboardedPrefs, 'exams.v1': _exams, ..._studied},
      extra: [studyClockProvider.overrideWithValue(() => now)],
    );
    await tester.pump();
    expect(find.byKey(const Key('focus-subject-English')), findsOneWidget);
    await tester.scrollUntilVisible(
        find.byKey(const Key('focus-today-subjects')), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('English 50 min · Maths 25 min'), findsOneWidget);
    await tester.scrollUntilVisible(
        find.byKey(const Key('focus-subject-Hindi')), -200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(const Key('focus-subject-Hindi')));
    await tester.pump();
    expect(
      tester
          .widget<ChoiceChip>(find.byKey(const Key('focus-subject-Hindi')))
          .selected,
      isTrue,
    );
    await tester.ensureVisible(find.byKey(const Key('focus-subject-other')));
    await tester.tap(find.byKey(const Key('focus-subject-other')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(
        find.byKey(const Key('focus-subject-field')), 'Geography');
    await tester.tap(find.byKey(const Key('focus-subject-save')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      tester
          .widget<ChoiceChip>(find.byKey(const Key('focus-subject-Geography')))
          .selected,
      isTrue,
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Weekly review shows focus by subject and exams not studied',
      (tester) async {
    await pumpScreen(
      tester,
      const ReviewScreen(),
      prefs: {...onboardedPrefs, 'exams.v1': _exams, ..._studied},
      extra: [plannerClockProvider.overrideWithValue(() => now)],
    );
    await settle(tester);
    expect(find.byKey(const Key('review-subject-English')), findsOneWidget);
    expect(find.text('50 min'), findsOneWidget);
    expect(find.textContaining('Most studied: English'), findsOneWidget);
    expect(find.textContaining('No focus time yet for Hindi'), findsOneWidget);
  });

  testWidgets('"kitna padha is hafte?" answers with minutes per subject',
      (tester) async {
    await pumpScreen(
      tester,
      const ChatScreen(),
      prefs: {...onboardedPrefs, 'exams.v1': _exams, ..._studied},
      extra: [
        clockProvider.overrideWithValue(() => now),
        aiGatewayProvider.overrideWithValue(FakeGateway()),
      ],
    );
    await tester.enterText(
        find.byKey(const Key('chat-input')), 'kitna padha is hafte?');
    await tester.pump();
    await tester.tap(find.byKey(const Key('chat-send')));
    await settle(tester);
    expect(find.textContaining('75', findRichText: true), findsWidgets);
    expect(find.textContaining('English: 50 min', findRichText: true),
        findsWidgets);
    expect(find.textContaining('Hindi', findRichText: true), findsWidgets);
  });
}
