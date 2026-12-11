import 'dart:async';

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

/// The user tapped a reminder, or one of its buttons.
@immutable
class ReminderTap {
  const ReminderTap({required this.itemId, this.action});

  /// The planner item's id (the notification's payload).
  final String itemId;

  /// "done", "snooze", or null for a tap on the notification itself.
  final String? action;
}

/// Shows reminders and alarms as phone notifications at a set time.
abstract interface class ReminderScheduler {
  /// Taps on AURIX notifications and their Done / Snooze buttons.
  Stream<ReminderTap> get taps;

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
    String? payload,
  });

  Future<void> cancel(int id);
}

/// The phone's notifications, through flutter_local_notifications.
class DeviceReminderScheduler implements ReminderScheduler {
  final _plugin = FlutterLocalNotificationsPlugin();
  final _taps = StreamController<ReminderTap>.broadcast();
  Future<void>? _ready;

  @override
  Stream<ReminderTap> get taps {
    // Listening sets up notifications, so taps that opened the app arrive.
    _init();
    return _taps.stream;
  }

  void _onResponse(NotificationResponse r) {
    final id = r.payload;
    if (id == null || id.isEmpty) return;
    _taps.add(ReminderTap(itemId: id, action: r.actionId));
  }

  Future<void> _init() => _ready ??= () async {
        tzdata.initializeTimeZones();
        try {
          final zone = await FlutterTimezone.getLocalTimezone();
          tz.setLocalLocation(tz.getLocation(zone.identifier));
        } catch (_) {
          tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
        }
        await _plugin.initialize(
          settings: InitializationSettings(
            android: const AndroidInitializationSettings('@mipmap/ic_launcher'),
            iOS: DarwinInitializationSettings(
              requestAlertPermission: false,
              requestBadgePermission: false,
              requestSoundPermission: false,
              notificationCategories: [
                DarwinNotificationCategory(
                  'aurix_reminder',
                  actions: [
                    DarwinNotificationAction.plain(
                      'done',
                      'Done',
                      options: {DarwinNotificationActionOption.foreground},
                    ),
                    DarwinNotificationAction.plain(
                      'snooze',
                      'Snooze 10 min',
                      options: {DarwinNotificationActionOption.foreground},
                    ),
                  ],
                ),
              ],
            ),
          ),
          onDidReceiveNotificationResponse: _onResponse,
        );
        // A tap that started the app.
        final launch = await _plugin.getNotificationAppLaunchDetails();
        final response = launch?.notificationResponse;
        if (launch?.didNotificationLaunchApp == true && response != null) {
          Future<void>.delayed(
            const Duration(milliseconds: 500),
            () => _onResponse(response),
          );
        }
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
    String? payload,
  }) async {
    await _init();
    if (repeat == RepeatRule.none && !at.isAfter(DateTime.now())) {
      return false;
    }
    const buttons = <AndroidNotificationAction>[
      AndroidNotificationAction('done', 'Done', showsUserInterface: true),
      AndroidNotificationAction(
        'snooze',
        'Snooze 10 min',
        showsUserInterface: true,
      ),
    ];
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
              actions: buttons,
            )
          : const AndroidNotificationDetails(
              'aurix_reminders',
              'Reminders',
              channelDescription: 'Reminders and tasks from AURIX.',
              importance: Importance.high,
              priority: Priority.high,
              category: AndroidNotificationCategory.reminder,
              actions: buttons,
            ),
      iOS: DarwinNotificationDetails(
        presentSound: true,
        categoryIdentifier: payload == null ? null : 'aurix_reminder',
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
        payload: payload,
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
