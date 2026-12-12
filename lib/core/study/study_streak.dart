import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../settings/settings_controller.dart';

/// Focus minutes saved for [day] by the focus timer.
int focusMinutesOn(SharedPreferences prefs, DateTime day) =>
    prefs.getInt('study.minutes.${day.year}-${day.month}-${day.day}') ?? 0;

/// Days in a row with some focus time, ending today; if today has none
/// yet, the run that ended yesterday still counts (it is not broken
/// until the day is over).
int studyStreak(SharedPreferences prefs, DateTime now) {
  var day = DateTime(now.year, now.month, now.day);
  if (focusMinutesOn(prefs, day) == 0) {
    day = DateTime(day.year, day.month, day.day - 1);
  }
  var n = 0;
  while (focusMinutesOn(prefs, day) > 0 && n < 3650) {
    n++;
    day = DateTime(day.year, day.month, day.day - 1);
  }
  return n;
}

/// Most days in a row with focus time in the last [lookBack] days.
int bestStreak(SharedPreferences prefs, DateTime now, {int lookBack = 365}) {
  var best = 0, run = 0;
  for (var i = lookBack; i >= 0; i--) {
    final d = DateTime(now.year, now.month, now.day - i);
    if (focusMinutesOn(prefs, d) > 0) {
      run++;
      if (run > best) best = run;
    } else {
      run = 0;
    }
  }
  return best;
}

/// Minutes of focus the user aims for each day (default 60).
final dailyStudyGoalProvider =
    NotifierProvider<DailyStudyGoal, int>(DailyStudyGoal.new);

class DailyStudyGoal extends Notifier<int> {
  static const key = 'study.dailyGoal';

  @override
  int build() => ref.watch(sharedPreferencesProvider).getInt(key) ?? 60;

  Future<void> set(int minutes) async {
    state = minutes.clamp(10, 600);
    await ref.read(sharedPreferencesProvider).setInt(key, state);
  }
}

/// "streak", "kitne din se padh raha hoon".
bool asksStreak(String message) =>
    RegExp(r'\b(streak|kitne din se|lagatar|days in a row)\b',
            caseSensitive: false)
        .hasMatch(message) &&
    !RegExp(r'\bhabits?\b', caseSensitive: false).hasMatch(message);
