import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../rituals/rituals.dart' show ritualBaseId, ritualIdLimit;
import 'cycle_store.dart';
import 'reminders.dart';

/// Local notifications on the phone. Nothing goes through a server.
class LocalReminderScheduler implements ReminderScheduler {
  /// Each scheduler owns a block of notification ids, so the cycle reminders
  /// and the daily rituals can be re-planned without touching each other.
  LocalReminderScheduler({
    this.minId = 0,
    this.maxId = 999,
    String channelId = 'cozymoon_gentle',
    String channelName = 'Gentle reminders',
    String channelDescription =
        'Period heads-ups, daily check-ins and checkup reminders',
  }) : _details = NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            channelName,
            channelDescription: channelDescription,
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
            // Hidden content on the lock screen; she sees it after unlocking.
            visibility: NotificationVisibility.private,
          ),
        );

  /// For the daily rituals (water, stretch, breathing, wind-down).
  factory LocalReminderScheduler.rituals() => LocalReminderScheduler(
        minId: ritualBaseId,
        maxId: ritualIdLimit - 1,
        channelId: 'cozymoon_rituals',
        channelName: 'Daily rituals',
        channelDescription: 'Water, stretching, breathing and wind-down nudges',
      );

  final int minId;
  final int maxId;
  final NotificationDetails _details;

  static final _plugin = FlutterLocalNotificationsPlugin();
  static Future<bool>? _ready;

  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  bool _mine(int id) => id >= minId && id <= maxId;

  Future<void> _cancelMine() async {
    final pending = await _plugin.pendingNotificationRequests();
    for (final p in pending) {
      if (_mine(p.id)) await _plugin.cancel(p.id);
    }
  }

  Future<bool> _init() async {
    if (!_supported) return false;
    return _ready ??= () async {
      tzdata.initializeTimeZones();
      await _plugin.initialize(const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ));
      return true;
    }();
  }

  @override
  Future<bool> notificationsAllowed() async {
    if (!await _init()) return true; // nothing to ask for, e.g. on the web
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await android?.areNotificationsEnabled() ?? true;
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
    await _cancelMine();
    for (final r in reminders.where((r) => _mine(r.id))) {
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
    await _cancelMine();
  }
}
