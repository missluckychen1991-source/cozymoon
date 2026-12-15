import 'dart:async';

import 'package:flutter/material.dart';

import 'cycle/cycle_models.dart' show addDays, dateOnly;
import 'cycle/cycle_store.dart';
import 'journal/journal_store.dart';
import 'lock/lock_controller.dart';
import 'models/cycle.dart';
import 'models/profile.dart';
import 'rituals/ritual_controller.dart';
import 'services/ambient_service.dart';
import 'services/profile_store.dart';

class AppState extends ChangeNotifier {
  AppState(
      {ProfileStore? store,
      AmbientService? ambient,
      CycleController? cycleTracker,
      RitualController? rituals,
      LockController? lock,
      JournalController? journal})
      : _store = store ?? ProfileStore(),
        ambient = ambient ?? AmbientService(),
        cycleTracker = cycleTracker ?? CycleController(),
        rituals = rituals ?? RitualController(),
        lock = lock ?? LockController(),
        journal = journal ?? JournalController() {
    this.cycleTracker.onCycleChanged = _syncCycleToProfile;
    this.cycleTracker.addListener(notifyListeners);
    this.rituals.addListener(notifyListeners);
    this.journal.addListener(notifyListeners);
  }

  final ProfileStore _store;

  /// The Cozy Nook sound mixer, shared so sounds keep playing across tabs.
  final AmbientService ambient;

  /// The period tracker: logs, forecast, reminders.
  final CycleController cycleTracker;

  /// Daily rituals: water, nourishing bites, stretch, breathing, wind-down.
  final RitualController rituals;

  /// The optional PIN lock in front of everything.
  final LockController lock;

  /// The mood-and-body journal and its gentle streaks.
  final JournalController journal;
  Profile _profile = const Profile();
  bool _loaded = false;
  bool nightMode = false;

  Profile get profile => _profile;
  bool get loaded => _loaded;
  CycleStatus get cycle => CycleStatus.from(_profile.lastPeriodStart,
      cycleLength: _profile.cycleLength);

  Future<void> load() async {
    _profile = await _store.load();
    await cycleTracker.load(
        seedLastStart: _profile.lastPeriodStart,
        typicalLength: _profile.cycleLength);
    await rituals.load();
    await lock.load();
    await journal.load();
    _loaded = true;
    notifyListeners();
  }

  Future<void> update(Profile profile) async {
    final oldStart = _profile.lastPeriodStart;
    _profile = profile;
    // A date set in onboarding or Settings becomes a logged period too.
    final newStart = profile.lastPeriodStart;
    if (newStart != null &&
        (oldStart == null || dateOnly(oldStart) != dateOnly(newStart)) &&
        !cycleTracker.periods.any((p) => p.start == dateOnly(newStart))) {
      final today = cycleTracker.today;
      var end = addDays(newStart, 4);
      if (end.isAfter(today)) end = today;
      unawaited(cycleTracker.logPeriod(newStart, end));
    }
    notifyListeners();
    await _store.save(profile);
  }

  /// Keeps Home's cycle mode in step with the tracker's latest period.
  void _syncCycleToProfile(DateTime? lastStart, int cycleLength) {
    if (lastStart == null) return;
    final length = cycleLength.clamp(21, 45);
    final same = _profile.lastPeriodStart != null &&
        dateOnly(_profile.lastPeriodStart!) == lastStart &&
        _profile.cycleLength == length;
    if (same) return;
    update(_profile.copyWith(lastPeriodStart: lastStart, cycleLength: length));
  }

  void toggleNight() {
    nightMode = !nightMode;
    notifyListeners();
  }

  Future<void> reset() async {
    await _store.clear();
    await cycleTracker.eraseAll();
    await rituals.eraseAll();
    await journal.eraseAll();
    await lock.disable();
    _profile = const Profile();
    notifyListeners();
  }
}

/// Makes [AppState] available to every screen.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
      : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
