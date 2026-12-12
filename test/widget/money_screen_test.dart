import 'package:aurix/core/ai/ai_gateway.dart';
import 'package:aurix/core/money/money.dart';
import 'package:aurix/features/chat/chat_controller.dart';
import 'package:aurix/features/chat/chat_screen.dart';
import 'package:aurix/features/money/money_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/fake_ai.dart';

final now = DateTime(2026, 12, 12, 10);

Future<void> _flush(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  testWidgets('Add spending and income, see totals, set a limit, delete',
      (tester) async {
    final store = InMemoryMoneyStore([
      MoneyItem(
        id: 'old',
        paise: 50000,
        category: MoneyCategory.food,
        note: 'Pizza',
        at: DateTime(2026, 11, 20),
      ),
    ]);
    await pumpScreen(
      tester,
      const MoneyScreen(),
      money: store,
      extra: [moneyClockProvider.overrideWithValue(() => now)],
    );
    await _flush(tester);
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.byKey(const Key('money-empty')), findsOneWidget);

    await tester.tap(find.byKey(const Key('money-add')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('money-amount')), '250');
    await tester.enterText(find.byKey(const Key('money-note')), 'Maths books');
    await tester.pump();
    await tester.tap(find.byKey(const Key('money-save')));
    await _flush(tester);

    await tester.tap(find.byKey(const Key('money-add')));
    await settle(tester);
    await tester.tap(find.descendant(
        of: find.byKey(const Key('money-kind')), matching: find.text('Earned')));
    await tester.enterText(find.byKey(const Key('money-amount')), '1500');
    await tester.enterText(find.byKey(const Key('money-note')), 'Editing');
    await tester.pump();
    await tester.tap(find.byKey(const Key('money-save')));
    await _flush(tester);

    expect(tester.widget<Text>(find.byKey(const Key('money-spent'))).data,
        '₹250');
    expect(tester.widget<Text>(find.byKey(const Key('money-earned'))).data,
        '₹1,500');
    expect(tester.widget<Text>(find.byKey(const Key('money-left'))).data,
        '₹1,250');
    expect(find.text('Study'), findsWidgets);

    await tester.tap(find.byKey(const Key('money-budget')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('budget-amount')), '300');
    await tester.tap(find.byKey(const Key('budget-save')));
    await _flush(tester);
    expect(find.textContaining('₹50 left of your ₹300 limit'), findsOneWidget);

    await tester.tap(find.byKey(const Key('money-prev')));
    await settle(tester);
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('Pizza'), findsOneWidget);
    await tester.tap(find.byKey(const Key('money-delete-old')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('gate-confirm')));
    await _flush(tester);
    expect(find.text('Pizza'), findsNothing);
    expect(store.items.any((m) => m.id == 'old'), isFalse);
  });

  testWidgets('Chat saves spending and answers "kitna kharcha hua"',
      (tester) async {
    final store = InMemoryMoneyStore();
    await pumpScreen(
      tester,
      const ChatScreen(),
      money: store,
      prefs: {...onboardedPrefs, 'money.budget': 20000},
      extra: [
        moneyClockProvider.overrideWithValue(() => now),
        clockProvider.overrideWithValue(() => now),
        aiGatewayProvider.overrideWithValue(FakeGateway()),
      ],
    );
    Future<void> say(String text) async {
      await tester.enterText(find.byKey(const Key('chat-input')), text);
      await tester.pump();
      await tester.tap(find.byKey(const Key('chat-send')));
      await _flush(tester);
    }

    await say('spent 180 on auto');
    expect(find.textContaining('₹180 on Travel', findRichText: true),
        findsOneWidget);
    expect(find.textContaining('₹20 left of your monthly limit',
        findRichText: true), findsOneWidget);
    await say('1500 mile editing se');
    expect(find.textContaining('+₹1,500', findRichText: true), findsOneWidget);
    await say('is mahine kitna kharcha hua?');
    expect(find.textContaining('spent ₹180, earned ₹1,500',
        findRichText: true), findsOneWidget);
    expect(store.items, hasLength(2));
  });
}
