import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// How a reminder repeats.
enum RepeatRule {
  none('Once'),
  daily('Every day'),
  weekdays('Mon to Fri'),
  weekly('Every week');

  const RepeatRule(this.label);
  final String label;

  static RepeatRule fromName(String? name) => RepeatRule.values
      .firstWhere((r) => r.name == name, orElse: () => RepeatRule.none);
}

/// Shows reminders and alarms as phone notifications at a set time.
abstract interface class ReminderScheduler {
  /// Asks for notification (and exact alarm) permission. True when allowed.
  Future<bool> requestPermission();

  /// Schedules one notification. [alarm] rings loudly and can wake the
  /// screen. Returns false when the time has passed or it could not be set.
  Future<bool> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime at,
    bool alarm = false,
    RepeatRule repeat = RepeatRule.none,
  });

  Future<void> cancel(int id);
}

/// The phone's notifications, through flutter_local_notifications.
class DeviceReminderScheduler implements ReminderScheduler {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;

  Future<void> _init() => _ready ??= () async {
        tzdata.initializeTimeZones();
        try {
          final zone = await FlutterTimezone.getLocalTimezone();
          tz.setLocalLocation(tz.getLocation(zone.identifier));
        } catch (_) {
          tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
        }
        await _plugin.initialize(
          settings: const InitializationSettings(
            android: AndroidInitializationSettings('@mipmap/ic_launcher'),
            iOS: DarwinInitializationSettings(
              requestAlertPermission: false,
              requestBadgePermission: false,
              requestSoundPermission: false,
            ),
          ),
        );
      }();

  @override
  Future<bool> requestPermission() async {
    await _init();
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      final ok = await android.requestNotificationsPermission() ?? true;
      // Exact timing; if refused, reminders may come a few minutes late.
      await android.requestExactAlarmsPermission();
      return ok;
    }
    final ios = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    return await ios?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        ) ??
        false;
  }

  Future<AndroidScheduleMode> _mode() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final exact = await android?.canScheduleExactNotifications() ?? true;
    return exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  @override
  Future<bool> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime at,
    bool alarm = false,
    RepeatRule repeat = RepeatRule.none,
  }) async {
    await _init();
    if (repeat == RepeatRule.none && !at.isAfter(DateTime.now())) {
      return false;
    }
    final details = NotificationDetails(
      android: alarm
          ? const AndroidNotificationDetails(
              'aurix_alarms',
              'Alarms',
              channelDescription: 'AURIX alarms ring loudly at the set time.',
              importance: Importance.max,
              priority: Priority.max,
              category: AndroidNotificationCategory.alarm,
              fullScreenIntent: true,
              audioAttributesUsage: AudioAttributesUsage.alarm,
            )
          : const AndroidNotificationDetails(
              'aurix_reminders',
              'Reminders',
              channelDescription: 'Reminders and tasks from AURIX.',
              importance: Importance.high,
              priority: Priority.high,
              category: AndroidNotificationCategory.reminder,
            ),
      iOS: DarwinNotificationDetails(
        presentSound: true,
        interruptionLevel:
            alarm ? InterruptionLevel.timeSensitive : InterruptionLevel.active,
      ),
    );
    final when = nextOccurrence(at, repeat, DateTime.now());
    try {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.from(when, tz.local),
        notificationDetails: details,
        androidScheduleMode: await _mode(),
        matchDateTimeComponents: switch (repeat) {
          RepeatRule.none => null,
          RepeatRule.daily => DateTimeComponents.time,
          RepeatRule.weekly => DateTimeComponents.dayOfWeekAndTime,
          // Mon to Fri is set as a daily ring; the planner skips weekends
          // by moving the next one when the item is opened.
          RepeatRule.weekdays => DateTimeComponents.time,
        },
      );
      return true;
    } catch (e) {
      debugPrint('Reminder not scheduled: $e');
      return false;
    }
  }

  @override
  Future<void> cancel(int id) async {
    await _init();
    await _plugin.cancel(id: id);
  }
}

/// The next time a repeating reminder rings at or after [now].
DateTime nextOccurrence(DateTime at, RepeatRule repeat, DateTime now) {
  if (repeat == RepeatRule.none || at.isAfter(now)) {
    if (repeat == RepeatRule.weekdays) return _skipWeekend(at);
    return at;
  }
  var next = DateTime(now.year, now.month, now.day, at.hour, at.minute);
  if (!next.isAfter(now)) next = next.add(const Duration(days: 1));
  switch (repeat) {
    case RepeatRule.weekly:
      while (next.weekday != at.weekday) {
        next = next.add(const Duration(days: 1));
      }
    case RepeatRule.weekdays:
      next = _skipWeekend(next);
    case RepeatRule.daily:
    case RepeatRule.none:
      break;
  }
  return next;
}

DateTime _skipWeekend(DateTime d) {
  var next = d;
  while (next.weekday == DateTime.saturday || next.weekday == DateTime.sunday) {
    next = next.add(const Duration(days: 1));
  }
  return next;
}

final reminderSchedulerProvider =
    Provider<ReminderScheduler>((ref) => DeviceReminderScheduler());
