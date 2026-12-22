import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cycle_models.dart';
import 'forecast.dart';
import 'reminders.dart';
import 'screenings.dart';

/// Her tracker choices.
class CycleSettings {
  const CycleSettings({
    this.lifeStage = LifeStage.notSure,
    this.showFertile = true,
    this.cloudBackup = false,
    this.reminders = const ReminderSettings(),
    this.screenings = screeningPresets,
  });

  final LifeStage lifeStage;
  final bool showFertile;

  /// Off by default: data stays on the phone until she turns backup on.
  final bool cloudBackup;
  final ReminderSettings reminders;
  final List<Screening> screenings;

  CycleSettings copyWith({
    LifeStage? lifeStage,
    bool? showFertile,
    bool? cloudBackup,
    ReminderSettings? reminders,
    List<Screening>? screenings,
  }) =>
      CycleSettings(
        lifeStage: lifeStage ?? this.lifeStage,
        showFertile: showFertile ?? this.showFertile,
        cloudBackup: cloudBackup ?? this.cloudBackup,
        reminders: reminders ?? this.reminders,
        screenings: screenings ?? this.screenings,
      );

  Map<String, Object?> toJson() => {
        'lifeStage': lifeStage.name,
        'showFertile': showFertile,
        'cloudBackup': cloudBackup,
        'reminders': reminders.toJson(),
        'screenings': [for (final s in screenings) s.toJson()],
      };

  factory CycleSettings.fromJson(Map<String, Object?> json) {
    final saved = <String, Map<String, Object?>>{
      for (final s in (json['screenings'] as List? ?? const []))
        if (s is Map && s['id'] is String)
          s['id'] as String: Map<String, Object?>.from(s),
    };
    return CycleSettings(
      lifeStage: LifeStage.values
              .where((v) => v.name == json['lifeStage'])
              .firstOrNull ??
          LifeStage.notSure,
      showFertile: json['showFertile'] as bool? ?? true,
      cloudBackup: json['cloudBackup'] as bool? ?? false,
      reminders: json['reminders'] is Map
          ? ReminderSettings.fromJson(
              Map<String, Object?>.from(json['reminders'] as Map))
          : const ReminderSettings(),
      screenings: [
        for (final p in screeningPresets)
          saved.containsKey(p.id) ? p.withSaved(saved[p.id]!) : p,
      ],
    );
  }
}

/// The on-phone copy. Always the first place data is written, so the
/// tracker works offline and in the web preview.
class CycleLocalStore {
  static const _key = 'cozymoon.cycle.v1';

  Future<(Map<String, DayLog>, CycleSettings)> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return (<String, DayLog>{}, const CycleSettings());
    try {
      final json = jsonDecode(raw) as Map<String, Object?>;
      final logs = <String, DayLog>{};
      for (final l in (json['logs'] as List? ?? const [])) {
        if (l is! Map) continue;
        final log = DayLog.fromJson(Map<String, Object?>.from(l));
        if (log != null) logs[log.key] = log;
      }
      final settings = json['settings'] is Map
          ? CycleSettings.fromJson(
              Map<String, Object?>.from(json['settings'] as Map))
          : const CycleSettings();
      return (logs, settings);
    } catch (_) {
      return (<String, DayLog>{}, const CycleSettings());
    }
  }

  Future<void> save(Map<String, DayLog> logs, CycleSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _key,
        jsonEncode({
          'logs': [for (final l in logs.values) l.toJson()],
          'settings': settings.toJson(),
        }));
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}

/// Her private cloud copy. See cloud_sync.dart for the Firestore version.
abstract class CycleCloud {
  bool get available;
  Future<List<DayLog>> fetchAll();
  Future<void> put(DayLog log);
  Future<void> remove(String dayKey);
  Future<void> deleteEverything();
}

class NoCloud implements CycleCloud {
  const NoCloud();
  @override
  bool get available => false;
  @override
  Future<List<DayLog>> fetchAll() async => const [];
  @override
  Future<void> put(DayLog log) async {}
  @override
  Future<void> remove(String dayKey) async {}
  @override
  Future<void> deleteEverything() async {}
}

/// Schedules notifications. See notification_service.dart.
abstract class ReminderScheduler {
  /// Whether the phone currently lets CozyMoon show notifications.
  Future<bool> notificationsAllowed();
  Future<bool> requestPermission();
  Future<void> schedule(List<PlannedReminder> reminders);
  Future<void> cancelAll();
}

class NoReminders implements ReminderScheduler {
  const NoReminders();
  @override
  Future<bool> notificationsAllowed() async => true;
  @override
  Future<bool> requestPermission() async => false;
  @override
  Future<void> schedule(List<PlannedReminder> reminders) async {}
  @override
  Future<void> cancelAll() async {}
}

const remindersBlockedText = 'Notifications are blocked for CozyMoon, so '
    'reminders can\'t show. You can allow them in your phone\'s settings.';

/// Holds her logs, settings and the forecast built from them.
class CycleController extends ChangeNotifier {
  CycleController({
    CycleLocalStore? local,
    CycleCloud? cloud,
    ReminderScheduler? reminders,
    DateTime Function()? clock,
  })  : _local = local ?? CycleLocalStore(),
        cloud = cloud ?? const NoCloud(),
        reminders = reminders ?? const NoReminders(),
        _clock = clock ?? DateTime.now;

  final CycleLocalStore _local;
  final CycleCloud cloud;
  final ReminderScheduler reminders;
  final DateTime Function() _clock;

  Map<String, DayLog> _logs = {};
  CycleSettings _settings = const CycleSettings();
  int _typicalLength = 28;
  Forecast? _forecast;
  String? syncError;
  bool _allowed = true;

  /// Called when the forecast changes, so the rest of the app (Home's
  /// Cozy Cocoon mode, the friend chat) uses the same dates.
  void Function(DateTime? lastStart, int cycleLength)? onCycleChanged;

  DateTime get today => dateOnly(_clock());
  Map<String, DayLog> get logs => Map.unmodifiable(_logs);
  CycleSettings get settings => _settings;
  DayLog? logFor(DateTime day) => _logs[dayKey(day)];

  Forecast get forecast => _forecast ??= CycleForecaster.forecast(
        _logs.values,
        settings: ForecastSettings(
            lifeStage: _settings.lifeStage, typicalCycleLength: _typicalLength),
        today: today,
      );

  /// True when period reminders are on but the phone would not show them.
  bool get shouldOfferReminders =>
      !_allowed && _settings.reminders.periodSoon && forecast.hasData;

  Future<void> _checkAllowed() async {
    try {
      final allowed = await reminders.notificationsAllowed();
      if (allowed == _allowed) return;
      _allowed = allowed;
      notifyListeners();
    } catch (e) {
      debugPrint('Notification permission unknown: $e');
    }
  }

  /// Asks the phone for permission. Returns whether reminders can show.
  Future<bool> askForNotifications() async {
    await reminders.requestPermission();
    await _checkAllowed();
    if (_allowed) await rescheduleReminders();
    return _allowed;
  }

  /// "Yes, remind me". If the phone says no, the switch goes off too, so
  /// Settings never claims a reminder that can't arrive.
  Future<bool> acceptReminders() async {
    final allowed = await askForNotifications();
    if (!allowed) await declineReminders();
    return allowed;
  }

  Future<void> declineReminders() => updateSettings(_settings.copyWith(
      reminders: _settings.reminders.copyWith(periodSoon: false)));

  List<Period> get periods => periodsFromLogs(_logs.values);

  Future<void> load({DateTime? seedLastStart, int typicalLength = 28}) async {
    _typicalLength = typicalLength;
    final (logs, settings) = await _local.load();
    _logs = logs;
    _settings = settings;
    // First run: carry over the date she gave in onboarding.
    if (_logs.isEmpty && seedLastStart != null) {
      for (var i = 0; i < 5; i++) {
        final d = addDays(seedLastStart, i);
        if (d.isAfter(today)) break;
        _logs[dayKey(d)] = DayLog(date: d, flow: FlowLevel.medium);
      }
      await _local.save(_logs, _settings);
    }
    _changed(notifyApp: false);
    unawaited(_checkAllowed());
    if (_settings.cloudBackup) unawaited(_pullFromCloud());
  }

  Future<void> saveDay(DayLog log) async {
    if (log.isEmpty) {
      _logs.remove(log.key);
    } else {
      _logs[log.key] = log;
    }
    _changed();
    await _local.save(_logs, _settings);
    if (_settings.cloudBackup) {
      await _cloudTry(
          () => log.isEmpty ? cloud.remove(log.key) : cloud.put(log));
    }
  }

  /// Marks every day from [start] to [end] as a period day (medium flow
  /// unless she already logged a flow).
  Future<void> logPeriod(DateTime start, DateTime end) async {
    final changed = <DayLog>[];
    for (var d = dateOnly(start);
        !d.isAfter(dateOnly(end));
        d = addDays(d, 1)) {
      final existing = _logs[dayKey(d)];
      if (existing != null && existing.flow.isBleeding) continue;
      final log =
          (existing ?? DayLog(date: d)).copyWith(flow: FlowLevel.medium);
      _logs[log.key] = log;
      changed.add(log);
    }
    _changed();
    await _local.save(_logs, _settings);
    if (_settings.cloudBackup) {
      await _cloudTry(() async {
        for (final l in changed) {
          await cloud.put(l);
        }
      });
    }
  }

  /// Clears bleeding from [day] onwards in the current run, so she can say
  /// "it ended yesterday".
  Future<void> endPeriodOn(DateTime lastDay) async {
    final p = periods.where((p) => !p.start.isAfter(lastDay)).lastOrNull;
    if (p == null) return;
    for (var d = addDays(lastDay, 1); !d.isAfter(p.end); d = addDays(d, 1)) {
      final log = _logs[dayKey(d)];
      if (log == null) continue;
      await saveDay(log.copyWith(flow: FlowLevel.none));
    }
  }

  Future<void> updateSettings(CycleSettings settings) async {
    final turnedOnBackup = settings.cloudBackup && !_settings.cloudBackup;
    _settings = settings;
    _changed();
    await _local.save(_logs, _settings);
    if (turnedOnBackup) await _pushAllToCloud();
  }

  /// Turns backup off and removes the cloud copy (the phone copy stays).
  Future<void> stopBackupAndDeleteCloud() async {
    await _cloudTry(cloud.deleteEverything);
    await updateSettings(_settings.copyWith(cloudBackup: false));
  }

  /// Deletes every cycle log and reminder on the phone, and in the cloud too
  /// unless [keepBackup] is set.
  Future<void> eraseAll({bool keepBackup = false}) async {
    if (!keepBackup) await _cloudTry(cloud.deleteEverything);
    await reminders.cancelAll();
    await _local.clear();
    _logs = {};
    _settings = const CycleSettings();
    _changed();
  }

  /// Re-plans notifications. Safe to call any time.
  Future<void> rescheduleReminders() async {
    try {
      await reminders.schedule(planReminders(
        forecast: forecast,
        settings: _settings.reminders,
        screenings: _settings.screenings,
        now: _clock(),
      ));
    } catch (e) {
      debugPrint('Reminders not scheduled: $e');
    }
  }

  void _changed({bool notifyApp = true}) {
    _forecast = null;
    notifyListeners();
    final f = forecast;
    if (notifyApp || f.hasData) {
      onCycleChanged?.call(
          f.lastStart, f.cyclesUsed > 0 ? f.roundedCycle : _typicalLength);
    }
    unawaited(rescheduleReminders());
  }

  Future<void> _pullFromCloud() async {
    await _cloudTry(() async {
      final remote = await cloud.fetchAll();
      var changed = false;
      for (final r in remote) {
        final mine = _logs[r.key];
        if (mine == null || r.updatedAt.isAfter(mine.updatedAt)) {
          _logs[r.key] = r;
          changed = true;
        }
      }
      if (changed) {
        _changed();
        await _local.save(_logs, _settings);
      }
      // Anything only on this phone goes up too.
      final remoteKeys = {for (final r in remote) r.key};
      for (final l in _logs.values) {
        if (!remoteKeys.contains(l.key)) await cloud.put(l);
      }
    });
  }

  Future<void> _pushAllToCloud() => _pullFromCloud();

  Future<void> _cloudTry(Future<void> Function() action) async {
    if (!cloud.available) return;
    try {
      await action();
      syncError = null;
    } catch (e) {
      syncError = 'Backup is paused (no connection). Your data is safe on '
          'this phone and will sync later.';
      debugPrint('Cycle sync failed: $e');
    }
  }
}
