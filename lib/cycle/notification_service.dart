import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'cycle_store.dart';
import 'reminders.dart';

/// Local notifications on the phone. Nothing goes through a server.
class LocalReminderScheduler implements ReminderScheduler {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'cozymoon_gentle',
      'Gentle reminders',
      channelDescription:
          'Period heads-ups, daily check-ins and checkup reminders',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      // Hidden content on the lock screen; she sees it after unlocking.
      visibility: NotificationVisibility.private,
    ),
  );

  Future<bool> _init() async {
    if (!_supported) return false;
    if (_ready) return true;
    tzdata.initializeTimeZones();
    await _plugin.initialize(const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    ));
    _ready = true;
    return true;
  }

  @override
  Future<bool> requestPermission() async {
    if (!await _init()) return false;
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await android?.requestNotificationsPermission() ?? false;
  }

  @override
  Future<void> schedule(List<PlannedReminder> reminders) async {
    if (!await _init()) return;
    await _plugin.cancelAll();
    for (final r in reminders) {
      // An absolute moment, so the phone's own time zone is respected.
      await _plugin.zonedSchedule(
        r.id,
        r.title,
        r.body,
        tz.TZDateTime.from(r.when, tz.UTC),
        _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  @override
  Future<void> cancelAll() async {
    if (!await _init()) return;
    await _plugin.cancelAll();
  }
}
