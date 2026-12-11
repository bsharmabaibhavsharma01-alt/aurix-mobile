import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/chat/chat_repository.dart';
import '../db/app_database.dart';

@immutable
class Deck {
  const Deck({required this.id, required this.name, required this.createdAt});

  final String id;
  final String name;
  final DateTime createdAt;
}

@immutable
class Flashcard {
  const Flashcard({
    required this.id,
    required this.deckId,
    required this.front,
    required this.back,
    required this.due,
    required this.createdAt,
    this.box = 1,
  });

  final String id;
  final String deckId;
  final String front;
  final String back;

  /// Leitner box: 1 new or forgotten, 5 well known.
  final int box;
  final DateTime due;
  final DateTime createdAt;

  Flashcard copyWith({String? front, String? back, int? box, DateTime? due}) =>
      Flashcard(
        id: id,
        deckId: deckId,
        front: front ?? this.front,
        back: back ?? this.back,
        box: box ?? this.box,
        due: due ?? this.due,
        createdAt: createdAt,
      );
}

/// Days until the next review for each Leitner box.
const leitnerDays = [0, 1, 3, 7, 14];

/// Moves a card after a review: knew it → next box, later review;
/// forgot → back to box 1, review again today.
Flashcard reviewed(Flashcard card,
    {required bool knew, required DateTime now}) {
  final box = knew ? (card.box + 1).clamp(1, 5) : 1;
  final today = DateTime(now.year, now.month, now.day);
  final due = knew ? today.add(Duration(days: leitnerDays[box - 1])) : now;
  return card.copyWith(box: box, due: due);
}

bool isDue(Flashcard card, DateTime now) => !card.due.isAfter(now);

abstract interface class FlashcardStore {
  Future<List<Deck>> decks();
  Future<List<Flashcard>> cards();
  Future<void> putDeck(Deck deck);
  Future<void> removeDeck(String id);
  Future<void> putCard(Flashcard card);
  Future<void> removeCard(String id);
}

class DriftFlashcardStore implements FlashcardStore {
  DriftFlashcardStore(this.db);

  final AppDatabase db;

  @override
  Future<List<Deck>> decks() async => [
        for (final r in await (db.select(db.studyDecks)
              ..orderBy([(d) => OrderingTerm.desc(d.createdAt)]))
            .get())
          Deck(id: r.id, name: r.name, createdAt: r.createdAt),
      ];

  @override
  Future<List<Flashcard>> cards() async => [
        for (final r in await (db.select(db.studyCards)
              ..orderBy([(c) => OrderingTerm.asc(c.createdAt)]))
            .get())
          Flashcard(
            id: r.id,
            deckId: r.deckId,
            front: r.front,
            back: r.back,
            box: r.box,
            due: r.due,
            createdAt: r.createdAt,
          ),
      ];

  @override
  Future<void> putDeck(Deck d) => db.into(db.studyDecks).insertOnConflictUpdate(
        StudyDecksCompanion.insert(
            id: d.id, name: d.name, createdAt: d.createdAt),
      );

  @override
  Future<void> removeDeck(String id) async {
    await (db.delete(db.studyCards)..where((c) => c.deckId.equals(id))).go();
    await (db.delete(db.studyDecks)..where((d) => d.id.equals(id))).go();
  }

  @override
  Future<void> putCard(Flashcard c) =>
      db.into(db.studyCards).insertOnConflictUpdate(
            StudyCardsCompanion.insert(
              id: c.id,
              deckId: c.deckId,
              front: c.front,
              back: c.back,
              box: Value(c.box),
              due: c.due,
              createdAt: c.createdAt,
            ),
          );

  @override
  Future<void> removeCard(String id) =>
      (db.delete(db.studyCards)..where((c) => c.id.equals(id))).go();
}

class InMemoryFlashcardStore implements FlashcardStore {
  InMemoryFlashcardStore({
    List<Deck> decks = const [],
    List<Flashcard> cards = const [],
  })  : deckList = [...decks],
        cardList = [...cards];

  final List<Deck> deckList;
  final List<Flashcard> cardList;

  @override
  Future<List<Deck>> decks() async => [...deckList];

  @override
  Future<List<Flashcard>> cards() async => [...cardList];

  @override
  Future<void> putDeck(Deck deck) async {
    deckList.removeWhere((d) => d.id == deck.id);
    deckList.insert(0, deck);
  }

  @override
  Future<void> removeDeck(String id) async {
    deckList.removeWhere((d) => d.id == id);
    cardList.removeWhere((c) => c.deckId == id);
  }

  @override
  Future<void> putCard(Flashcard card) async {
    final i = cardList.indexWhere((c) => c.id == card.id);
    if (i >= 0) {
      cardList[i] = card;
    } else {
      cardList.add(card);
    }
  }

  @override
  Future<void> removeCard(String id) async =>
      cardList.removeWhere((c) => c.id == id);
}

final flashcardStoreProvider = Provider<FlashcardStore>(
  (ref) => DriftFlashcardStore(ref.watch(appDatabaseProvider)),
);

final studyClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

@immutable
class FlashcardState {
  const FlashcardState({this.decks = const [], this.cards = const []});

  final List<Deck> decks;
  final List<Flashcard> cards;

  List<Flashcard> inDeck(String deckId) =>
      cards.where((c) => c.deckId == deckId).toList();
}

final flashcardsProvider =
    NotifierProvider<FlashcardController, FlashcardState>(
  FlashcardController.new,
);

class FlashcardController extends Notifier<FlashcardState> {
  int _counter = 0;
  Future<void>? _loading;

  FlashcardStore get _store => ref.read(flashcardStoreProvider);
  DateTime _now() => ref.read(studyClockProvider)();

  @override
  FlashcardState build() {
    _loading = _load();
    return const FlashcardState();
  }

  Future<void> _load() async {
    try {
      final store = ref.read(flashcardStoreProvider);
      final decks = await store.decks();
      final cards = await store.cards();
      if (ref.mounted) state = FlashcardState(decks: decks, cards: cards);
    } catch (_) {
      // A closed database leaves study empty.
    }
  }

  Future<void> ready() => _loading ?? Future<void>.value();

  String _id(String prefix) {
    _counter++;
    return '$prefix-${_now().microsecondsSinceEpoch}-$_counter';
  }

  Future<Deck> addDeck(String name) async {
    await ready();
    final deck = Deck(id: _id('d'), name: name.trim(), createdAt: _now());
    state = FlashcardState(decks: [deck, ...state.decks], cards: state.cards);
    await _store.putDeck(deck);
    return deck;
  }

  Future<void> renameDeck(String id, String name) async {
    await ready();
    final old = state.decks.where((d) => d.id == id).firstOrNull;
    if (old == null || name.trim().isEmpty) return;
    final deck = Deck(id: id, name: name.trim(), createdAt: old.createdAt);
    state = FlashcardState(
      decks: [for (final d in state.decks) d.id == id ? deck : d],
      cards: state.cards,
    );
    await _store.putDeck(deck);
  }

  Future<void> removeDeck(String id) async {
    await ready();
    state = FlashcardState(
      decks: state.decks.where((d) => d.id != id).toList(),
      cards: state.cards.where((c) => c.deckId != id).toList(),
    );
    await _store.removeDeck(id);
  }

  /// Adds cards, skipping empty ones and fronts already in the deck.
  Future<int> addCards(String deckId, List<(String, String)> pairs) async {
    await ready();
    final have =
        state.inDeck(deckId).map((c) => c.front.trim().toLowerCase()).toSet();
    final added = <Flashcard>[];
    for (final (front, back) in pairs) {
      final f = front.trim();
      final b = back.trim();
      if (f.isEmpty || b.isEmpty || have.contains(f.toLowerCase())) continue;
      have.add(f.toLowerCase());
      added.add(
        Flashcard(
          id: _id('c'),
          deckId: deckId,
          front: f,
          back: b,
          due: _now(),
          createdAt: _now(),
        ),
      );
    }
    state =
        FlashcardState(decks: state.decks, cards: [...state.cards, ...added]);
    for (final c in added) {
      await _store.putCard(c);
    }
    return added.length;
  }

  Future<void> editCard(String id, String front, String back) async {
    await ready();
    final old = state.cards.where((c) => c.id == id).firstOrNull;
    if (old == null || front.trim().isEmpty || back.trim().isEmpty) return;
    await _put(old.copyWith(front: front.trim(), back: back.trim()));
  }

  Future<void> removeCard(String id) async {
    await ready();
    state = FlashcardState(
      decks: state.decks,
      cards: state.cards.where((c) => c.id != id).toList(),
    );
    await _store.removeCard(id);
  }

  Future<void> review(String id, {required bool knew}) async {
    await ready();
    final old = state.cards.where((c) => c.id == id).firstOrNull;
    if (old == null) return;
    await _put(reviewed(old, knew: knew, now: _now()));
  }

  Future<void> _put(Flashcard card) async {
    state = FlashcardState(
      decks: state.decks,
      cards: [for (final c in state.cards) c.id == card.id ? card : c],
    );
    await _store.putCard(card);
  }
}

/// Reads cards from pasted notes: one per line, as "front - back",
/// "front: back", "front = back", or "Q: … / A: …" pairs.
List<(String, String)> cardsFromNotes(String notes) {
  final lines = notes
      .split(RegExp(r'\r?\n'))
      .map((l) => l.trim().replaceFirst(RegExp(r'^(?:[-*•]|\d+[.)])\s*'), ''))
      .where((l) => l.isNotEmpty)
      .toList();
  final out = <(String, String)>[];
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    final q = RegExp(r'^(?:q|question)\s*[:.]\s*(.+)$', caseSensitive: false)
        .firstMatch(line);
    if (q != null && i + 1 < lines.length) {
      final a =
          RegExp(r'^(?:a|ans|answer)\s*[:.]\s*(.+)$', caseSensitive: false)
              .firstMatch(lines[i + 1]);
      if (a != null) {
        out.add((q.group(1)!, a.group(1)!));
        i++;
        continue;
      }
    }
    final m =
        RegExp(r'^(.{1,120}?)\s+(?:-|–|—|=|:)\s+(.+)$').firstMatch(line) ??
            RegExp(r'^([^:]{1,80}):\s*(.+)$').firstMatch(line);
    if (m != null) out.add((m.group(1)!, m.group(2)!));
  }
  return out;
}
