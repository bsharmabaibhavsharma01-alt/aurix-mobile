import 'dart:async';

import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/app_database.dart';
import '../settings/settings_controller.dart';
import '../../features/chat/chat_repository.dart' show appDatabaseProvider;

/// Spending categories, with words that point to them.
enum MoneyCategory {
  food('Food', ['food', 'khana', 'lunch', 'dinner', 'breakfast', 'snack', 'chai', 'tea', 'coffee', 'pizza', 'burger', 'restaurant', 'zomato', 'swiggy', 'grocery', 'groceries', 'sabzi', 'milk', 'doodh']),
  travel('Travel', ['auto', 'bus', 'train', 'metro', 'taxi', 'uber', 'ola', 'rapido', 'petrol', 'diesel', 'fuel', 'ticket', 'travel', 'cab']),
  study('Study', ['book', 'books', 'pen', 'pens', 'copy', 'notebook', 'fees', 'fee', 'tuition', 'course', 'exam', 'stationery', 'school', 'college']),
  bills('Bills', ['recharge', 'bill', 'electricity', 'wifi', 'internet', 'rent', 'emi', 'gas', 'water', 'mobile']),
  shopping('Shopping', ['shopping', 'clothes', 'shirt', 'shoes', 'amazon', 'flipkart', 'meesho', 'gift', 'watch']),
  fun('Fun', ['movie', 'game', 'games', 'netflix', 'party', 'outing', 'trip']),
  health('Health', ['medicine', 'doctor', 'hospital', 'pharmacy', 'gym']),
  other('Other', []),
  income('Income', []);

  const MoneyCategory(this.label, this.words);

  final String label;
  final List<String> words;

  static MoneyCategory fromName(String? n) => MoneyCategory.values
      .firstWhere((c) => c.name == n, orElse: () => MoneyCategory.other);
}

/// Picks a category from the note's words.
MoneyCategory guessCategory(String note) {
  final words = note.toLowerCase().split(RegExp(r'[^a-z]+'));
  for (final c in MoneyCategory.values) {
    if (c.words.any(words.contains)) return c;
  }
  return MoneyCategory.other;
}

@immutable
class MoneyItem {
  const MoneyItem({
    required this.id,
    required this.paise,
    required this.category,
    required this.at,
    this.earned = false,
    this.note = '',
  });

  final String id;
  final int paise;
  final bool earned;
  final MoneyCategory category;
  final String note;
  final DateTime at;

  double get rupees => paise / 100;
}

/// "₹1,250" or "₹12.50".
String rupees(int paise) {
  final whole = paise ~/ 100;
  final part = paise % 100;
  final s = whole.toString();
  // Indian grouping: 12,34,567
  String grouped;
  if (s.length <= 3) {
    grouped = s;
  } else {
    final last3 = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    grouped = '${parts.join(',')},$last3';
  }
  return part == 0
      ? '₹$grouped'
      : '₹$grouped.${part.toString().padLeft(2, '0')}';
}

abstract interface class MoneyStore {
  Future<List<MoneyItem>> all();
  Future<void> put(MoneyItem item);
  Future<void> remove(String id);
}

class DriftMoneyStore implements MoneyStore {
  DriftMoneyStore(this.db);

  final AppDatabase db;

  @override
  Future<List<MoneyItem>> all() async => [
        for (final r in await (db.select(db.moneyEntries)
              ..orderBy([(m) => OrderingTerm.desc(m.at)]))
            .get())
          MoneyItem(
            id: r.id,
            paise: r.paise,
            earned: r.earned,
            category: MoneyCategory.fromName(r.category),
            note: r.note,
            at: r.at,
          ),
      ];

  @override
  Future<void> put(MoneyItem m) =>
      db.into(db.moneyEntries).insertOnConflictUpdate(MoneyEntriesCompanion.insert(
            id: m.id,
            paise: m.paise,
            earned: Value(m.earned),
            category: m.category.name,
            note: Value(m.note),
            at: m.at,
          ));

  @override
  Future<void> remove(String id) =>
      (db.delete(db.moneyEntries)..where((m) => m.id.equals(id))).go();
}

class InMemoryMoneyStore implements MoneyStore {
  InMemoryMoneyStore([List<MoneyItem>? items]) : items = [...?items];

  final List<MoneyItem> items;

  @override
  Future<List<MoneyItem>> all() async =>
      [...items]..sort((a, b) => b.at.compareTo(a.at));

  @override
  Future<void> put(MoneyItem item) async {
    items.removeWhere((m) => m.id == item.id);
    items.add(item);
  }

  @override
  Future<void> remove(String id) async => items.removeWhere((m) => m.id == id);
}

final moneyStoreProvider = Provider<MoneyStore>(
  (ref) => DriftMoneyStore(ref.watch(appDatabaseProvider)),
);

final moneyClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final moneyProvider =
    NotifierProvider<MoneyController, List<MoneyItem>>(MoneyController.new);

/// Everything spent and earned, newest first.
class MoneyController extends Notifier<List<MoneyItem>> {
  Future<void>? _loading;
  int _counter = 0;

  @override
  List<MoneyItem> build() {
    _loading = _load();
    return const [];
  }

  Future<void> _load() async {
    try {
      final items = await ref.read(moneyStoreProvider).all();
      if (ref.mounted) state = items;
    } catch (_) {
      // A closed database leaves the list empty.
    }
  }

  Future<void> ready() => _loading ?? Future<void>.value();

  Future<MoneyItem> add(
    int paise, {
    bool earned = false,
    String note = '',
    MoneyCategory? category,
    DateTime? at,
  }) async {
    await ready();
    final now = ref.read(moneyClockProvider)();
    _counter++;
    final clean = note.trim();
    final item = MoneyItem(
      id: 'm${now.microsecondsSinceEpoch}$_counter',
      paise: paise,
      earned: earned,
      category: earned
          ? MoneyCategory.income
          : (category ?? guessCategory(clean)),
      note: clean.length > 80 ? clean.substring(0, 80) : clean,
      at: at ?? now,
    );
    state = [item, ...state]..sort((a, b) => b.at.compareTo(a.at));
    await ref.read(moneyStoreProvider).put(item);
    return item;
  }

  Future<void> remove(String id) async {
    await ready();
    state = state.where((m) => m.id != id).toList();
    await ref.read(moneyStoreProvider).remove(id);
  }
}

/// Spent and earned in one month, with spending by category.
@immutable
class MonthMoney {
  const MonthMoney(this.spent, this.earned, this.byCategory, this.items);

  final int spent;
  final int earned;
  final Map<MoneyCategory, int> byCategory;
  final List<MoneyItem> items;

  int get left => earned - spent;
}

MonthMoney monthMoney(List<MoneyItem> all, DateTime month) {
  final items = [
    for (final m in all)
      if (m.at.year == month.year && m.at.month == month.month) m,
  ];
  var spent = 0, earned = 0;
  final by = <MoneyCategory, int>{};
  for (final m in items) {
    if (m.earned) {
      earned += m.paise;
    } else {
      spent += m.paise;
      by[m.category] = (by[m.category] ?? 0) + m.paise;
    }
  }
  final sorted = Map.fromEntries(
      by.entries.toList()..sort((a, b) => b.value.compareTo(a.value)));
  return MonthMoney(spent, earned, sorted, items);
}

/// Monthly spending limit in paise (0 = none), kept in app storage.
final budgetProvider =
    NotifierProvider<BudgetController, int>(BudgetController.new);

class BudgetController extends Notifier<int> {
  static const _key = 'money.budget';

  @override
  int build() => ref.watch(sharedPreferencesProvider).getInt(_key) ?? 0;

  Future<void> set(int paise) async {
    state = paise < 0 ? 0 : paise;
    await ref.read(sharedPreferencesProvider).setInt(_key, state);
  }
}

/// A chat message about money.
sealed class MoneyCommand {
  const MoneyCommand();
}

class AddMoney extends MoneyCommand {
  const AddMoney(this.paise, this.note, {this.earned = false});
  final int paise;
  final String note;
  final bool earned;
}

class AskMoney extends MoneyCommand {
  const AskMoney({this.lastMonth = false});
  final bool lastMonth;
}

final _amount = r'(?:₹|rs\.?|inr)?\s*(\d{1,7}(?:,\d{2,3})*(?:\.\d{1,2})?)\s*(?:₹|rs\.?|rupees?|rupaye|rupay|rupiya)?';

int? _paise(String raw) {
  final v = double.tryParse(raw.replaceAll(',', ''));
  if (v == null || v <= 0 || v > 10000000) return null;
  return (v * 100).round();
}

String _cleanNote(String s) => s
    .trim()
    .replaceAll(RegExp(r'^(?:on|for|ka|ki|ke|pe|par|me|mein|se|from)\s+', caseSensitive: false), '')
    .replaceAll(RegExp(r'\s+(?:pe|par|me|mein|ka|ki|ke)\s*(?:kharch\w*|spend|diye|lage)?$', caseSensitive: false), '')
    .replaceAll(RegExp(r'\s+(?:kharch\w*|liya|liye|diye|lage|mile|mila)$', caseSensitive: false), '')
    .trim();

/// "spent 200 on books", "₹150 auto", "kharcha 300 petrol",
/// "khane pe 120 kharch kiye", "earned 1500 from editing",
/// "1500 mile editing se", "is mahine kitna kharcha hua?".
MoneyCommand? parseMoneyCommand(String message) {
  final t = message.trim().replaceAll(RegExp(r'[.!।]+$'), '');
  final lower = t.toLowerCase();
  if (RegExp(r'(kitna|how much|total).*(kharch|spent|spend|kharcha)|(kharch|spent|spending).*(kitna|how much|total)')
      .hasMatch(lower)) {
    return AskMoney(
        lastMonth: RegExp(r'last month|pichhle mahine|pichle mahine').hasMatch(lower));
  }
  RegExpMatch? m;
  // Earned.
  m = RegExp('^(?:earned|got|received|income|kamaye|kamaya)\\s+$_amount\\s*(.*)\$',
          caseSensitive: false)
      .firstMatch(t);
  m ??= RegExp('^$_amount\\s+(?:mile|mila|kamaye|kamaya|earned|received)\\s*(.*)\$',
          caseSensitive: false)
      .firstMatch(t);
  if (m != null) {
    final p = _paise(m.group(1)!);
    if (p != null) return AddMoney(p, _cleanNote(m.group(2) ?? ''), earned: true);
  }
  // Spent: "spent 200 on books", "kharcha 300 petrol", "paid 99 for recharge".
  m = RegExp('^(?:spent|spend|paid|kharcha|kharch|expense)\\s+$_amount\\s*(.*)\$',
          caseSensitive: false)
      .firstMatch(t);
  // "200 spent on books", "120 ka khana", "₹150 auto", "300 rupaye petrol mein".
  m ??= RegExp('^(?:₹|rs\\.?\\s*)(\\d{1,7}(?:,\\d{2,3})*(?:\\.\\d{1,2})?)\\s+(.+)\$',
          caseSensitive: false)
      .firstMatch(t);
  m ??= RegExp('^(\\d{1,7}(?:\\.\\d{1,2})?)\\s*(?:₹|rs\\.?|rupees?|rupaye|rupay)?\\s+(?:spent|kharch\\w*|ka|ki|ke)\\s+(.+)\$',
          caseSensitive: false)
      .firstMatch(t);
  // "khane pe 120 kharch kiye", "petrol mein 300 lage".
  final back = RegExp('^(.+?)\\s+(?:pe|par|me|mein|ke\\s+liye)\\s+$_amount\\s*(?:kharch\\w*|lage|diye|spent)(?:\\s+(?:kiye|kiya|ho\\s+gaye|hue))?\$',
          caseSensitive: false)
      .firstMatch(t);
  if (back != null) {
    final p = _paise(back.group(2)!);
    if (p != null) return AddMoney(p, _cleanNote(back.group(1)!));
  }
  if (m != null) {
    final p = _paise(m.group(1)!);
    final note = _cleanNote(m.group(2) ?? '');
    if (p != null) return AddMoney(p, note);
  }
  return null;
}
