import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/chat/chat_repository.dart';
import '../db/app_database.dart';
import '../settings/settings_controller.dart';

/// Where a memory came from.
enum MemorySource {
  /// The user typed or said "remember…", or added it on the Memory screen.
  you,

  /// AURIX noticed it in a message and the user tapped Remember.
  suggested,
}

/// One fact AURIX keeps about the user.
@immutable
class MemoryItem {
  const MemoryItem({
    required this.id,
    required this.text,
    required this.createdAt,
    this.source = MemorySource.you,
  });

  final String id;
  final String text;
  final DateTime createdAt;
  final MemorySource source;

  MemoryItem copyWith({String? text}) => MemoryItem(
        id: id,
        text: text ?? this.text,
        createdAt: createdAt,
        source: source,
      );
}

/// Most memories kept; the oldest go first when full.
const int maxMemories = 200;

/// Longest memory, in characters.
const int maxMemoryLength = 300;

/// Saves memories. Drift (encrypted database) on phones, in memory in tests.
abstract interface class MemoryStore {
  Future<List<MemoryItem>> all();
  Future<void> put(MemoryItem item);
  Future<void> remove(String id);
  Future<void> clear();
}

class DriftMemoryStore implements MemoryStore {
  DriftMemoryStore(this.db);

  final AppDatabase db;

  @override
  Future<List<MemoryItem>> all() async {
    final rows = await (db.select(db.memories)
          ..orderBy([(m) => OrderingTerm.desc(m.createdAt)]))
        .get();
    return [
      for (final r in rows)
        MemoryItem(
          id: r.id,
          text: r.content,
          createdAt: r.createdAt,
          source: r.source == 'suggested'
              ? MemorySource.suggested
              : MemorySource.you,
        ),
    ];
  }

  @override
  Future<void> put(MemoryItem item) =>
      db.into(db.memories).insertOnConflictUpdate(
            MemoriesCompanion.insert(
              id: item.id,
              content: item.text,
              createdAt: item.createdAt,
              source: Value(item.source.name),
            ),
          );

  @override
  Future<void> remove(String id) =>
      (db.delete(db.memories)..where((m) => m.id.equals(id))).go();

  @override
  Future<void> clear() => db.delete(db.memories).go();
}

/// Keeps memories in memory only (tests, or when the database is closed).
class InMemoryMemoryStore implements MemoryStore {
  InMemoryMemoryStore([List<MemoryItem> items = const []]) : items = [...items];

  final List<MemoryItem> items;

  @override
  Future<List<MemoryItem>> all() async =>
      ([...items]..sort((a, b) => b.createdAt.compareTo(a.createdAt)));

  @override
  Future<void> put(MemoryItem item) async {
    items.removeWhere((m) => m.id == item.id);
    items.add(item);
  }

  @override
  Future<void> remove(String id) async => items.removeWhere((m) => m.id == id);

  @override
  Future<void> clear() async => items.clear();
}

final memoryStoreProvider = Provider<MemoryStore>(
  (ref) => DriftMemoryStore(ref.watch(appDatabaseProvider)),
);

final memoryClockProvider =
    Provider<DateTime Function()>((ref) => DateTime.now);

/// Memory on or off (Settings and the Memory screen). On by default.
final memoryEnabledProvider =
    NotifierProvider<MemoryEnabled, bool>(MemoryEnabled.new);

class MemoryEnabled extends Notifier<bool> {
  static const _key = 'memory.enabled';

  @override
  bool build() => ref.watch(sharedPreferencesProvider).getBool(_key) ?? true;

  Future<void> set(bool on) async {
    state = on;
    final SharedPreferences prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool(_key, on);
  }
}

/// All memories, newest first. Loads from the store once, then every change
/// goes through this controller so the list is always current.
final memoriesProvider =
    NotifierProvider<MemoryController, List<MemoryItem>>(MemoryController.new);

class MemoryController extends Notifier<List<MemoryItem>> {
  int _counter = 0;
  Future<void>? _loading;

  MemoryStore get _store => ref.read(memoryStoreProvider);

  @override
  List<MemoryItem> build() {
    _loading = _load();
    return const [];
  }

  Future<void> _load() async {
    try {
      final items = await ref.read(memoryStoreProvider).all();
      if (ref.mounted) state = items;
    } catch (_) {
      // A closed database leaves memory empty; chat still works.
    }
  }

  /// Waits until the saved memories are loaded (tests and first use).
  Future<void> ready() => _loading ?? Future<void>.value();

  String _newId() {
    _counter++;
    return 'm-${ref.read(memoryClockProvider)().microsecondsSinceEpoch}'
        '-$_counter';
  }

  /// Saves a new memory, unless the same one is already there.
  /// Returns the saved item, or null for a duplicate or empty text.
  Future<MemoryItem?> add(
    String text, {
    MemorySource source = MemorySource.you,
  }) async {
    await ready();
    final clean = cleanMemory(text);
    if (clean.isEmpty || contains(clean)) return null;
    final item = MemoryItem(
      id: _newId(),
      text: clean,
      createdAt: ref.read(memoryClockProvider)(),
      source: source,
    );
    var next = [item, ...state];
    final dropped = next.length > maxMemories
        ? next.sublist(maxMemories)
        : const <MemoryItem>[];
    next = next.take(maxMemories).toList();
    state = next;
    await _store.put(item);
    for (final d in dropped) {
      await _store.remove(d.id);
    }
    return item;
  }

  Future<void> edit(String id, String text) async {
    await ready();
    final clean = cleanMemory(text);
    if (clean.isEmpty) return;
    final old = state.where((m) => m.id == id).firstOrNull;
    if (old == null) return;
    final item = old.copyWith(text: clean);
    state = [for (final m in state) m.id == id ? item : m];
    await _store.put(item);
  }

  Future<void> remove(String id) async {
    await ready();
    state = state.where((m) => m.id != id).toList();
    await _store.remove(id);
  }

  Future<void> clear() async {
    await ready();
    state = const [];
    await _store.clear();
  }

  bool contains(String text) {
    final key = _normal(text);
    return state.any((m) => _normal(m.text) == key);
  }

  /// Memories whose words match [query] best (for "forget …").
  List<MemoryItem> find(String query) {
    final words = _words(query);
    if (words.isEmpty) return const [];
    final scored = <(MemoryItem, double)>[];
    for (final m in state) {
      final have = _words(m.text);
      final hits = words.where(have.contains).length;
      final score = hits / words.length;
      if (score >= 0.5) scored.add((m, score));
    }
    scored.sort((a, b) => b.$2.compareTo(a.$2));
    if (scored.isEmpty) return const [];
    final best = scored.first.$2;
    return [
      for (final s in scored)
        if (s.$2 == best) s.$1,
    ];
  }
}

/// Tidies a memory: trims, removes a trailing full stop, caps the length,
/// and starts with a capital letter.
String cleanMemory(String text) {
  var t = text.trim().replaceAll(RegExp(r'\s+'), ' ');
  while (t.endsWith('.') || t.endsWith('।') || t.endsWith('!')) {
    t = t.substring(0, t.length - 1).trimRight();
  }
  if (t.length > maxMemoryLength) t = t.substring(0, maxMemoryLength).trim();
  if (t.isEmpty) return t;
  return t[0].toUpperCase() + t.substring(1);
}

String _normal(String text) => _words(text).join(' ');

const _stopWords = {
  'the',
  'a',
  'an',
  'is',
  'am',
  'are',
  'my',
  'that',
  'i',
  'me',
  'to',
  'of',
  'hai',
  'hain',
  'ki',
  'ka',
  'ke',
  'ko',
  'mera',
  'meri',
  'mere',
  'main',
  'about',
  'please',
  'ye',
  'yeh',
  'woh',
  'vo',
  'wali',
  'wala',
  'wale',
  'vali',
  'vala',
  'baat',
  'cheez',
  'thing',
  'memory',
  'fact',
  'old',
  'purani',
  'purana',
  'वाली',
  'बात',
  'मेरा',
  'मेरी',
  'है',
};

List<String> _words(String text) => text
    .toLowerCase()
    .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))
    .where((w) => w.isNotEmpty && !_stopWords.contains(w))
    .toList();

/// What the memory card above the chat box offers.
enum MemoryOfferKind { save, forget }

/// A memory change waiting for the user's tap.
@immutable
class MemoryOffer {
  const MemoryOffer.save(this.text, {this.source = MemorySource.you})
      : kind = MemoryOfferKind.save,
        items = const [];

  const MemoryOffer.forget(this.items)
      : kind = MemoryOfferKind.forget,
        text = '',
        source = MemorySource.you;

  final MemoryOfferKind kind;
  final String text;
  final List<MemoryItem> items;
  final MemorySource source;
}

final memoryOfferProvider =
    NotifierProvider<MemoryOfferController, MemoryOffer?>(
  MemoryOfferController.new,
);

class MemoryOfferController extends Notifier<MemoryOffer?> {
  @override
  MemoryOffer? build() => null;

  void offer(MemoryOffer? offer) => state = offer;

  void dismiss() => state = null;
}
