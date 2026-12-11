import 'dart:async';

import 'package:aurix/core/planner/reminders.dart';

/// Records reminders instead of using the phone's notifications.
class FakeReminderScheduler implements ReminderScheduler {
  FakeReminderScheduler({this.allowed = true});

  bool allowed;
  int permissionAsks = 0;
  final Map<int, ({String title, DateTime at, bool alarm, RepeatRule repeat})>
      scheduled = {};
  final List<int> cancelled = [];
  final _taps = StreamController<ReminderTap>.broadcast();

  @override
  Stream<ReminderTap> get taps => _taps.stream;

  /// Acts as if the user tapped a notification button.
  void tap(String itemId, String? action) =>
      _taps.add(ReminderTap(itemId: itemId, action: action));

  @override
  Future<bool> requestPermission() async {
    permissionAsks++;
    return allowed;
  }

  @override
  Future<bool> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime at,
    bool alarm = false,
    RepeatRule repeat = RepeatRule.none,
    String? payload,
  }) async {
    if (!allowed) return false;
    scheduled[id] = (title: title, at: at, alarm: alarm, repeat: repeat);
    return true;
  }

  @override
  Future<void> cancel(int id) async {
    cancelled.add(id);
    scheduled.remove(id);
  }
}
