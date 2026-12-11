import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'settings_controller.dart';

/// The cards on Home that you can hide or move.
enum HomeCard {
  quick('Quick actions'),
  ai('AI brain'),
  recent('Recent chat'),
  today('Today'),
  habits('Habits and routines'),
  progress('Build progress'),
  coming('Coming to AURIX');

  const HomeCard(this.label);
  final String label;
}

@immutable
class HomeLayout {
  const HomeLayout(this.order, this.hidden);

  static final standard = HomeLayout(HomeCard.values, const {});

  final List<HomeCard> order;
  final Set<HomeCard> hidden;

  List<HomeCard> get shown =>
      [for (final c in order) if (!hidden.contains(c)) c];

  String encode() => [
        for (final c in order) '${hidden.contains(c) ? '-' : ''}${c.name}',
      ].join(',');

  /// Reads a saved layout. Unknown names are skipped; cards added in a
  /// later version show at the end.
  static HomeLayout decode(String? raw) {
    if (raw == null || raw.isEmpty) return standard;
    final order = <HomeCard>[];
    final hidden = <HomeCard>{};
    for (final part in raw.split(',')) {
      final off = part.startsWith('-');
      final name = off ? part.substring(1) : part;
      final card = HomeCard.values.where((c) => c.name == name).firstOrNull;
      if (card == null || order.contains(card)) continue;
      order.add(card);
      if (off) hidden.add(card);
    }
    for (final c in HomeCard.values) {
      if (!order.contains(c)) order.add(c);
    }
    return HomeLayout(order, hidden);
  }
}

final homeLayoutProvider =
    NotifierProvider<HomeLayoutController, HomeLayout>(HomeLayoutController.new);

class HomeLayoutController extends Notifier<HomeLayout> {
  static const _key = 'home.layout';

  @override
  HomeLayout build() =>
      HomeLayout.decode(ref.watch(sharedPreferencesProvider).getString(_key));

  Future<void> _set(HomeLayout l) async {
    state = l;
    await ref.read(sharedPreferencesProvider).setString(_key, l.encode());
  }

  Future<void> setShown(HomeCard card, bool shown) => _set(HomeLayout(
        state.order,
        shown ? ({...state.hidden}..remove(card)) : {...state.hidden, card},
      ));

  /// Moves a card up (-1) or down (+1).
  Future<void> move(HomeCard card, int by) async {
    final list = [...state.order];
    final i = list.indexOf(card);
    final j = i + by;
    if (i < 0 || j < 0 || j >= list.length) return;
    list
      ..removeAt(i)
      ..insert(j, card);
    await _set(HomeLayout(list, state.hidden));
  }

  Future<void> reset() async {
    state = HomeLayout.standard;
    await ref.read(sharedPreferencesProvider).remove(_key);
  }
}
