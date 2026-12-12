import 'package:aurix/core/money/money.dart';
import 'package:flutter_test/flutter_test.dart';

AddMoney _add(String s) => parseMoneyCommand(s)! as AddMoney;

void main() {
  test('Reads spending in English and Hinglish', () {
    var a = _add('spent 200 on books');
    expect((a.paise, a.note, a.earned), (20000, 'books', false));
    a = _add('₹150 auto');
    expect((a.paise, a.note), (15000, 'auto'));
    a = _add('kharcha 300 petrol');
    expect((a.paise, a.note), (30000, 'petrol'));
    a = _add('120 ka khana');
    expect((a.paise, a.note), (12000, 'khana'));
    a = _add('khane pe 120 kharch kiye');
    expect((a.paise, a.note), (12000, 'khane'));
    a = _add('paid Rs 99.50 for recharge');
    expect((a.paise, a.note), (9950, 'recharge'));
    a = _add('spent 1,250 rupees on shoes');
    expect((a.paise, a.note), (125000, 'shoes'));
  });

  test('Reads money coming in and questions about spending', () {
    var a = _add('earned 1500 from editing');
    expect((a.paise, a.note, a.earned), (150000, 'editing', true));
    a = _add('1500 mile editing se');
    expect((a.paise, a.earned), (150000, true));
    expect(parseMoneyCommand('is mahine kitna kharcha hua?'), isA<AskMoney>());
    final q = parseMoneyCommand('how much did I spend last month?')! as AskMoney;
    expect(q.lastMonth, isTrue);
  });

  test('Leaves other messages alone', () {
    expect(parseMoneyCommand('remind me at 5 pm'), isNull);
    expect(parseMoneyCommand('call 98765 43210'), isNull);
    expect(parseMoneyCommand('what is GST'), isNull);
    expect(parseMoneyCommand('spent 0 on nothing'), isNull);
  });

  test('Categories, Indian rupee format and month totals', () {
    expect(guessCategory('auto to school'), MoneyCategory.travel);
    expect(guessCategory('Maths books'), MoneyCategory.study);
    expect(guessCategory('zomato pizza'), MoneyCategory.food);
    expect(guessCategory('something'), MoneyCategory.other);
    expect(rupees(12345678), '₹1,23,456.78');
    expect(rupees(50000), '₹500');
    expect(rupees(100000000), '₹10,00,000');
    final dec = DateTime(2026, 12, 5);
    final items = [
      MoneyItem(id: 'a', paise: 20000, category: MoneyCategory.food, at: dec),
      MoneyItem(id: 'b', paise: 50000, category: MoneyCategory.study, at: dec),
      MoneyItem(
          id: 'c',
          paise: 150000,
          earned: true,
          category: MoneyCategory.income,
          at: dec),
      MoneyItem(
          id: 'd',
          paise: 99900,
          category: MoneyCategory.food,
          at: DateTime(2026, 11, 30)),
    ];
    final m = monthMoney(items, DateTime(2026, 12, 12));
    expect((m.spent, m.earned, m.left), (70000, 150000, 80000));
    expect(m.byCategory.keys.first, MoneyCategory.study);
    expect(m.items, hasLength(3));
  });
}
