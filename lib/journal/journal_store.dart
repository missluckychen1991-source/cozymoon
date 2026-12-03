import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../cycle/cycle_models.dart' show dateOnly, dayKey;
import 'journal_models.dart';
import 'streaks.dart';

/// The mood-and-body journal. Pages stay on this phone.
class JournalController extends ChangeNotifier {
  JournalController({DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  static const _kEntries = 'journal.entries.v1';
  static const _kSettings = 'journal.settings.v1';

  final Map<String, JournalEntry> _entries = {};
  JournalSettings _settings = const JournalSettings();

  DateTime get today => dateOnly(_clock());
  JournalSettings get settings => _settings;

  /// Newest first.
  List<JournalEntry> get entries =>
      _entries.values.toList()..sort((a, b) => b.date.compareTo(a.date));

  JournalEntry? entryFor(DateTime day) => _entries[dayKey(day)];

  CozyStreak get streak =>
      computeStreak(_entries.values.map((e) => e.date), today,
          restDays: _settings.restDays);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _entries.clear();
    try {
      final raw = prefs.getString(_kEntries);
      if (raw != null) {
        for (final e in jsonDecode(raw) as List) {
          if (e is! Map) continue;
          final entry = JournalEntry.fromJson(Map<String, Object?>.from(e));
          if (entry != null) _entries[dayKey(entry.date)] = entry;
        }
      }
      final s = prefs.getString(_kSettings);
      if (s != null) {
        _settings = JournalSettings.fromJson(
            Map<String, Object?>.from(jsonDecode(s) as Map));
      }
    } catch (_) {
      // A damaged save never blocks the app.
    }
    notifyListeners();
  }

  /// Saves a page. An empty page removes that day instead.
  Future<void> save(JournalEntry entry) async {
    if (entry.isEmpty) {
      _entries.remove(dayKey(entry.date));
    } else {
      _entries[dayKey(entry.date)] = entry;
    }
    notifyListeners();
    await _persist();
  }

  Future<void> delete(DateTime day) async {
    _entries.remove(dayKey(day));
    notifyListeners();
    await _persist();
  }

  Future<void> updateSettings(JournalSettings settings) async {
    _settings = settings;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kSettings, jsonEncode(settings.toJson()));
  }

  Future<void> eraseAll() async {
    _entries.clear();
    _settings = const JournalSettings();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kEntries);
    await prefs.remove(_kSettings);
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _kEntries, jsonEncode([for (final e in entries) e.toJson()]));
  }
}
