import 'package:cozymoon/app_state.dart';
import 'package:cozymoon/cycle/cycle_models.dart';
import 'package:cozymoon/cycle/cycle_store.dart';
import 'package:cozymoon/cycle/export.dart';
import 'package:cozymoon/cycle/forecast.dart';
import 'package:cozymoon/cycle/reminders.dart';
import 'package:cozymoon/cycle/screenings.dart';
import 'package:cozymoon/models/profile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeCloud implements CycleCloud {
  final docs = <String, DayLog>{};
  @override
  bool get available => true;
  @override
  Future<List<DayLog>> fetchAll() async => docs.values.toList();
  @override
  Future<void> put(DayLog log) async => docs[log.key] = log;
  @override
  Future<void> remove(String dayKey) async => docs.remove(dayKey);
  @override
  Future<void> deleteEverything() async => docs.clear();
}

class FakeScheduler implements ReminderScheduler {
  bool allowed = true;
  @override
  Future<bool> notificationsAllowed() async => allowed;
  List<PlannedReminder> last = [];
  bool cancelled = false;
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<void> schedule(List<PlannedReminder> reminders) async =>
      last = reminders;
  @override
  Future<void> cancelAll() async {
    cancelled = true;
    last = [];
  }
}

List<DayLog> regular(DateTime first, int cycles, {int length = 28}) => [
      for (var c = 0; c < cycles; c++)
        for (var i = 0; i < 5; i++)
          DayLog(date: addDays(first, c * length + i), flow: FlowLevel.medium),
    ];

void main() {
  final now = DateTime(2026, 3, 10, 12);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('planReminders', () {
    final forecast = CycleForecaster.forecast(
        regular(DateTime(2026, 1, 1), 3), // starts Jan 1, Jan 29, Feb 26
        today: DateTime(2026, 3, 10));

    test('period soon fires days before the earliest expected day', () {
      final plan = planReminders(
          forecast: forecast,
          settings: const ReminderSettings(periodSoonDaysBefore: 2),
          screenings: const [],
          now: now);
      final soon = plan.singleWhere((r) => r.id == periodSoonId);
      // next ~Mar 26, earliest Mar 23 (range 3 with 2 cycles), minus 2 days
      expect(soon.when, DateTime(2026, 3, 21, 9));
      expect(soon.body, isNot(contains('period')));
    });

    test('non-discreet wording names the date', () {
      final plan = planReminders(
          forecast: forecast,
          settings: const ReminderSettings(discreet: false),
          screenings: const [],
          now: now);
      expect(plan.single.body, contains('Mar 26'));
    });

    test('each kind can be switched off on its own', () {
      final screenings = [
        screeningPresets.first
            .copyWith(enabled: true, due: DateTime(2026, 6, 1)),
      ];
      final all = planReminders(
          forecast: forecast,
          settings: const ReminderSettings(logToday: true),
          screenings: screenings,
          now: now);
      expect(all.where((r) => r.id == periodSoonId), hasLength(1));
      expect(all.where((r) => r.id >= logTodayBaseId && r.id < screeningBaseId),
          hasLength(logTodayDays));
      expect(all.where((r) => r.id >= screeningBaseId), hasLength(2));

      final noPeriod = planReminders(
          forecast: forecast,
          settings: const ReminderSettings(periodSoon: false, logToday: true),
          screenings: screenings,
          now: now);
      expect(noPeriod.where((r) => r.id == periodSoonId), isEmpty);

      final noScreenings = planReminders(
          forecast: forecast,
          settings: const ReminderSettings(screenings: false),
          screenings: screenings,
          now: now);
      expect(noScreenings.where((r) => r.id >= screeningBaseId), isEmpty);
    });

    test('log today starts tomorrow once today\'s time has passed', () {
      final plan = planReminders(
          forecast: forecast,
          settings: const ReminderSettings(
              periodSoon: false, logToday: true, logHour: 8),
          screenings: const [],
          now: now);
      expect(plan.first.when, DateTime(2026, 3, 11, 8));
      expect(plan.last.when, DateTime(2026, 4, 9, 8));
    });

    test('screenings: a week before and on the day, past ones skipped', () {
      final s = [
        screeningPresets[0].copyWith(enabled: true, due: DateTime(2026, 3, 14)),
        screeningPresets[1].copyWith(enabled: true, due: DateTime(2026, 2, 1)),
        screeningPresets[2].copyWith(enabled: false, due: DateTime(2026, 9, 1)),
      ];
      final plan = planReminders(
          forecast: forecast,
          settings: const ReminderSettings(periodSoon: false),
          screenings: s,
          now: now);
      expect(plan, hasLength(1)); // week-before already passed
      expect(plan.single.when, DateTime(2026, 3, 14, 10));
      expect(plan.single.title, contains('Yearly checkup'));
    });

    test('no period heads-up while late', () {
      final late = CycleForecaster.forecast(regular(DateTime(2026, 1, 1), 2),
          today: DateTime(2026, 3, 10));
      expect(late.daysLate, greaterThan(0));
      final plan = planReminders(
          forecast: late,
          settings: const ReminderSettings(),
          screenings: const [],
          now: now);
      expect(plan, isEmpty);
    });

    test('marking a screening done moves the due date one interval on', () {
      final s = screeningPresets
          .firstWhere((x) => x.id == 'mammogram')
          .markDone(DateTime(2026, 3, 10));
      expect(s.due, DateTime(2028, 3, 10));
      expect(s.enabled, isTrue);
    });
  });

  group('CycleController', () {
    CycleController make({FakeCloud? cloud, FakeScheduler? reminders}) =>
        CycleController(
          cloud: cloud,
          reminders: reminders,
          clock: () => now,
        );

    test('logs persist on the phone', () async {
      final c = make();
      await c.load();
      await c.logPeriod(DateTime(2026, 3, 1), DateTime(2026, 3, 4));
      await c.saveDay(DayLog(
          date: DateTime(2026, 3, 2),
          flow: FlowLevel.heavy,
          symptoms: {Symptom.cramps},
          pain: 6));

      final again = make();
      await again.load();
      expect(again.periods.single,
          Period(DateTime(2026, 3, 1), DateTime(2026, 3, 4)));
      expect(again.logFor(DateTime(2026, 3, 2))!.pain, 6);
      expect(again.logFor(DateTime(2026, 3, 2))!.flow, FlowLevel.heavy);
    });

    test('logging dates keeps a flow she already chose', () async {
      final c = make();
      await c.load();
      await c.saveDay(
          DayLog(date: DateTime(2026, 3, 1), flow: FlowLevel.veryHeavy));
      await c.logPeriod(DateTime(2026, 3, 1), DateTime(2026, 3, 3));
      expect(c.logFor(DateTime(2026, 3, 1))!.flow, FlowLevel.veryHeavy);
      expect(c.logFor(DateTime(2026, 3, 3))!.flow, FlowLevel.medium);
    });

    test('ending a period early clears the later days', () async {
      final c = make();
      await c.load();
      await c.logPeriod(DateTime(2026, 3, 1), DateTime(2026, 3, 6));
      await c.endPeriodOn(DateTime(2026, 3, 3));
      expect(c.periods.single.end, DateTime(2026, 3, 3));
    });

    test('onboarding date seeds the tracker on first run', () async {
      final c = make();
      await c.load(seedLastStart: DateTime(2026, 3, 1));
      expect(c.periods.single.start, DateTime(2026, 3, 1));
      expect(c.forecast.hasData, isTrue);
    });

    test('backup is off until she turns it on, then uploads everything',
        () async {
      final cloud = FakeCloud();
      final c = make(cloud: cloud);
      await c.load();
      await c.logPeriod(DateTime(2026, 3, 1), DateTime(2026, 3, 2));
      expect(cloud.docs, isEmpty);

      await c.updateSettings(c.settings.copyWith(cloudBackup: true));
      expect(cloud.docs.keys, containsAll(['2026-03-01', '2026-03-02']));

      await c.saveDay(DayLog(date: DateTime(2026, 3, 5), moods: {Mood.calm}));
      expect(cloud.docs.keys, contains('2026-03-05'));

      await c.stopBackupAndDeleteCloud();
      expect(cloud.docs, isEmpty);
      expect(c.settings.cloudBackup, isFalse);
      expect(c.periods, isNotEmpty); // phone copy stays
    });

    test('newer cloud entries win when syncing a new phone', () async {
      final cloud = FakeCloud();
      cloud.docs['2026-02-01'] =
          DayLog(date: DateTime(2026, 2, 1), flow: FlowLevel.light);
      final c = make(cloud: cloud);
      await c.load();
      await c.updateSettings(c.settings.copyWith(cloudBackup: true));
      expect(c.logFor(DateTime(2026, 2, 1))!.flow, FlowLevel.light);
    });

    test('erase removes phone data, cloud data and reminders', () async {
      final cloud = FakeCloud();
      final reminders = FakeScheduler();
      final c = make(cloud: cloud, reminders: reminders);
      await c.load();
      await c.updateSettings(c.settings.copyWith(cloudBackup: true));
      await c.logPeriod(DateTime(2026, 3, 1), DateTime(2026, 3, 2));
      await c.eraseAll();
      expect(c.logs, isEmpty);
      expect(cloud.docs, isEmpty);
      expect(reminders.cancelled, isTrue);
      final again = make();
      await again.load();
      expect(again.logs, isEmpty);
    });

    test('erase can keep the backup, which comes back when turned on',
        () async {
      final cloud = FakeCloud();
      final c = make(cloud: cloud);
      await c.load();
      await c.updateSettings(c.settings.copyWith(cloudBackup: true));
      await c.logPeriod(DateTime(2026, 3, 1), DateTime(2026, 3, 2));
      await c.eraseAll(keepBackup: true);
      expect(c.logs, isEmpty);
      expect(c.settings.cloudBackup, isFalse);
      expect(cloud.docs, hasLength(2));
      await c.updateSettings(c.settings.copyWith(cloudBackup: true));
      expect(c.logs, hasLength(2));
    });

    test('reminders are re-planned when logs change', () async {
      final reminders = FakeScheduler();
      final c = make(reminders: reminders);
      await c.load();
      await c.logPeriod(DateTime(2026, 3, 1), DateTime(2026, 3, 3));
      await c.rescheduleReminders();
      expect(reminders.last.map((r) => r.id), contains(periodSoonId));
    });

    test('settings survive a restart', () async {
      final c = make();
      await c.load();
      final s = c.settings;
      await c.updateSettings(s.copyWith(
        lifeStage: LifeStage.perimenopause,
        reminders: s.reminders.copyWith(logToday: true, logHour: 21),
        screenings: [
          for (final x in s.screenings)
            x.id == 'mammogram'
                ? x.copyWith(enabled: true, due: DateTime(2027, 1, 5))
                : x,
        ],
      ));
      final again = make();
      await again.load();
      expect(again.settings.lifeStage, LifeStage.perimenopause);
      expect(again.settings.reminders.logToday, isTrue);
      expect(again.settings.reminders.logHour, 21);
      final m =
          again.settings.screenings.firstWhere((x) => x.id == 'mammogram');
      expect(m.enabled, isTrue);
      expect(m.due, DateTime(2027, 1, 5));
    });
  });

  test('the Home cycle mode follows the tracker', () async {
    final state = AppState(cycleTracker: CycleController(clock: () => now));
    await state.load();
    await state.cycleTracker
        .logPeriod(DateTime(2026, 3, 8), DateTime(2026, 3, 10));
    await Future<void>.delayed(Duration.zero);
    expect(state.profile.lastPeriodStart, DateTime(2026, 3, 8));

    // A date picked in onboarding becomes a logged period.
    await state.update(state.profile.copyWith(
        lastPeriodStart: DateTime(2026, 2, 8), checkIn: CheckIn.crampy));
    await Future<void>.delayed(Duration.zero);
    expect(state.cycleTracker.periods.map((p) => p.start),
        contains(DateTime(2026, 2, 8)));
  });

  test('exports: doctor summary and CSV', () {
    final logs = [
      ...regular(DateTime(2026, 1, 1), 3),
      DayLog(
          date: DateTime(2026, 2, 27),
          flow: FlowLevel.heavy,
          pain: 7,
          symptoms: {Symptom.hotFlash},
          note: 'tired, "achy"'),
    ];
    final f = CycleForecaster.forecast(logs, today: DateTime(2026, 3, 10));
    final summary = doctorSummary(f, periodsFromLogs(logs), logs,
        today: DateTime(2026, 3, 10));
    expect(summary, contains('Last period started: 2026-02-26'));
    expect(summary, contains('Recent cycle lengths: 28, 28'));
    expect(summary, contains('worst pain 7/10'));
    expect(summary, contains('Hot flash: 1'));

    final csv = logsToCsv(logs);
    expect(csv.split('\n').first, 'date,flow,pain,moods,symptoms,note');
    expect(csv, contains('2026-02-27,heavy,7,,hotFlash,"tired, ""achy"""'));
  });
}
