import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/chat/chat_repository.dart';
import '../db/app_database.dart';

@immutable
class DocItem {
  const DocItem({
    required this.id,
    required this.name,
    required this.kind,
    required this.text,
    required this.addedAt,
    this.pages = 0,
  });

  final String id;
  final String name;
  final String kind;
  final String text;
  final int pages;
  final DateTime addedAt;

  int get words => text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;

  DocItem renamed(String name) => DocItem(
        id: id,
        name: name,
        kind: kind,
        text: text,
        addedAt: addedAt,
        pages: pages,
      );
}

abstract interface class DocStore {
  Future<List<DocItem>> all();
  Future<void> put(DocItem doc);
  Future<void> remove(String id);
}

class DriftDocStore implements DocStore {
  DriftDocStore(this.db);

  final AppDatabase db;

  @override
  Future<List<DocItem>> all() async => [
        for (final r in await (db.select(db.documents)
              ..orderBy([(d) => OrderingTerm.desc(d.addedAt)]))
            .get())
          DocItem(
            id: r.id,
            name: r.name,
            kind: r.kind,
            text: r.content,
            pages: r.pages,
            addedAt: r.addedAt,
          ),
      ];

  @override
  Future<void> put(DocItem d) => db.into(db.documents).insertOnConflictUpdate(
        DocumentsCompanion.insert(
          id: d.id,
          name: d.name,
          kind: d.kind,
          content: d.text,
          pages: Value(d.pages),
          addedAt: d.addedAt,
        ),
      );

  @override
  Future<void> remove(String id) =>
      (db.delete(db.documents)..where((d) => d.id.equals(id))).go();
}

class InMemoryDocStore implements DocStore {
  InMemoryDocStore([List<DocItem> docs = const []]) : docs = [...docs];

  final List<DocItem> docs;

  @override
  Future<List<DocItem>> all() async =>
      [...docs]..sort((a, b) => b.addedAt.compareTo(a.addedAt));

  @override
  Future<void> put(DocItem doc) async {
    docs.removeWhere((d) => d.id == doc.id);
    docs.add(doc);
  }

  @override
  Future<void> remove(String id) async => docs.removeWhere((d) => d.id == id);
}

final docStoreProvider = Provider<DocStore>(
  (ref) => DriftDocStore(ref.watch(appDatabaseProvider)),
);

final docClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final documentsProvider =
    NotifierProvider<DocController, List<DocItem>>(DocController.new);

class DocController extends Notifier<List<DocItem>> {
  int _counter = 0;
  Future<void>? _loading;

  DocStore get _store => ref.read(docStoreProvider);

  @override
  List<DocItem> build() {
    _loading = _load();
    return const [];
  }

  Future<void> _load() async {
    try {
      final docs = await ref.read(docStoreProvider).all();
      if (ref.mounted) state = docs;
    } catch (_) {
      // A closed database leaves the file list empty.
    }
  }

  Future<void> ready() => _loading ?? Future<void>.value();

  Future<DocItem> add({
    required String name,
    required String kind,
    required String text,
    int pages = 0,
  }) async {
    await ready();
    _counter++;
    final now = ref.read(docClockProvider)();
    final doc = DocItem(
      id: 'doc-${now.microsecondsSinceEpoch}-$_counter',
      name: name,
      kind: kind,
      text: text,
      pages: pages,
      addedAt: now,
    );
    state = [doc, ...state];
    await _store.put(doc);
    return doc;
  }

  Future<void> rename(String id, String name) async {
    await ready();
    final old = state.where((d) => d.id == id).firstOrNull;
    if (old == null || name.trim().isEmpty) return;
    final doc = old.renamed(name.trim());
    state = [for (final d in state) d.id == id ? doc : d];
    await _store.put(doc);
  }

  Future<void> remove(String id) async {
    await ready();
    state = state.where((d) => d.id != id).toList();
    await _store.remove(id);
  }
}
