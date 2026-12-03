import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../cycle/cycle_store.dart' show ReminderScheduler, NoReminders;
import 'rituals.dart';

/// Her daily rituals: what she picked, today's ticks, and their reminders.
/// Everything stays on the phone.
class RitualController extends ChangeNotifier {
  RitualController({ReminderScheduler? reminders, DateTime Function()? clock})
      : reminders = reminders ?? const NoReminders(),
        _clock = clock ?? DateTime.now;

  final ReminderScheduler reminders;
  final DateTime Function() _clock;

  static const _settingsKey = 'cozymoon.rituals.settings.v1';
  static const _dayKey = 'cozymoon.rituals.day.v1';

  RitualSettings _settings = RitualSettings();
  Map<RitualKind, int> _values = {};
  String _date = '';

  RitualSettings get settings => _settings;

  String _today() {
    final n = _clock();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  /// Fresh ticks each new day.
  void _rollOver() {
    final today = _today();
    if (_date != today) {
      _date = today;
      _values = {};
    }
  }

  Map<RitualKind, int> get today {
    _rollOver();
    return Map.unmodifiable(_values);
  }

  int value(RitualKind k) => today[k] ?? 0;
  bool done(RitualKind k) => isDone(ritualFor(k), value(k));

  /// (done, shown) for the Home card.
  (int, int) get summary {
    final shown = _settings.shown;
    return (shown.where((r) => done(r.kind)).length, shown.length);
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final s = prefs.getString(_settingsKey);
      if (s != null) {
        _settings = RitualSettings.fromJson(
            Map<String, Object?>.from(jsonDecode(s) as Map));
      }
      final d = prefs.getString(_dayKey);
      if (d != null) {
        final j = jsonDecode(d) as Map;
        _date = j['date'] as String? ?? '';
        final v = Map<String, Object?>.from(j['values'] as Map? ?? {});
        _values = {
          for (final k in RitualKind.values)
            if (v[k.name] is num) k: (v[k.name] as num).toInt(),
        };
      }
    } catch (_) {
      _settings = RitualSettings();
      _values = {};
    }
    _rollOver();
    notifyListeners();
    await rescheduleReminders();
  }

  Future<void> setValue(RitualKind k, int v) async {
    _rollOver();
    final wasDone = done(k);
    _values[k] = v < 0 ? 0 : v;
    notifyListeners();
    await _saveDay();
    // Once it's done, today's reminder for it isn't needed any more.
    if (wasDone != done(k)) await rescheduleReminders();
  }

  Future<void> addWater(int delta) => setValue(
      RitualKind.water, (value(RitualKind.water) + delta).clamp(0, 20));

  Future<void> toggle(RitualKind k, int index) =>
      setValue(k, toggleTick(value(k), index));

  Future<void> complete(RitualKind k) => setValue(k, ritualFor(k).goal);

  /// Returns false if she turned a reminder on but the phone said no.
  Future<bool> updatePref(RitualKind k, RitualPref p) async {
    final turningOn = p.remind && !_settings[k].remind;
    var allowed = true;
    if (turningOn) {
      try {
        allowed = await reminders.requestPermission();
      } catch (_) {
        allowed = false;
      }
    }
    _settings = _settings.withPref(k, p);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_settingsKey, jsonEncode(_settings.toJson()));
    await rescheduleReminders();
    return allowed;
  }

  Future<void> rescheduleReminders() async {
    try {
      await reminders.schedule(planRitualReminders(
          settings: _settings, today: today, now: _clock()));
    } catch (e) {
      debugPrint('Ritual reminders not scheduled: $e');
    }
  }

  Future<void> eraseAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_settingsKey);
    await prefs.remove(_dayKey);
    _settings = RitualSettings();
    _values = {};
    try {
      await reminders.cancelAll();
    } catch (_) {}
    notifyListeners();
  }

  Future<void> _saveDay() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _dayKey,
        jsonEncode({
          'date': _date,
          'values': {for (final e in _values.entries) e.key.name: e.value},
        }));
  }
}
