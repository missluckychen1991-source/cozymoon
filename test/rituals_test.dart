import 'package:cozymoon/app_state.dart';
import 'package:cozymoon/cycle/cycle_store.dart';
import 'package:cozymoon/cycle/reminders.dart';
import 'package:cozymoon/rituals/ritual_controller.dart';
import 'package:cozymoon/rituals/rituals.dart';
import 'package:cozymoon/screens/rituals_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeScheduler implements ReminderScheduler {
  bool allowed = true;
  @override
  Future<bool> notificationsAllowed() async => allowed;
  List<PlannedReminder> last = [];
  bool allow = true;
  bool asked = false;
  @override
  Future<bool> requestPermission() async {
    asked = true;
    return allow;
  }

  @override
  Future<void> schedule(List<PlannedReminder> reminders) async =>
      last = reminders;
  @override
  Future<void> cancelAll() async => last = [];
}

RitualSettings _remindWater({int hour = 11}) => RitualSettings().withPref(
    RitualKind.water, RitualPref(remind: true, hour: hour, minute: 0));

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('planRitualReminders', () {
    final morning = DateTime(2026, 12, 3, 9);

    test('nothing is scheduled until she asks for a reminder', () {
      expect(
          planRitualReminders(
              settings: RitualSettings(), today: const {}, now: morning),
          isEmpty);
    });

    test('one a day for the coming week, at her time, in the rituals id block',
        () {
      final plan = planRitualReminders(
          settings: _remindWater(), today: const {}, now: morning);
      expect(plan, hasLength(ritualReminderDays + 1));
      expect(plan.first.when, DateTime(2026, 12, 3, 11));
      expect(plan.last.when, DateTime(2026, 12, 10, 11));
      expect(plan.map((r) => r.id).toSet(), hasLength(plan.length));
      for (final r in plan) {
        expect(r.id, inInclusiveRange(ritualBaseId, ritualIdLimit - 1));
      }
    });

    test('skips a time that has passed and today once it is done', () {
      final late = planRitualReminders(
          settings: _remindWater(),
          today: const {},
          now: DateTime(2026, 12, 3, 12));
      expect(late.first.when, DateTime(2026, 12, 4, 11));

      final done = planRitualReminders(
          settings: _remindWater(),
          today: const {RitualKind.water: 6},
          now: morning);
      expect(done.first.when, DateTime(2026, 12, 4, 11));
    });

    test('a hidden ritual never reminds', () {
      final s = _remindWater().withPref(RitualKind.water,
          const RitualPref(shown: false, remind: true, hour: 11, minute: 0));
      expect(planRitualReminders(settings: s, today: const {}, now: morning),
          isEmpty);
    });

    test('ids never collide across rituals', () {
      var s = RitualSettings();
      for (final r in rituals) {
        s = s.withPref(r.kind, s[r.kind].copyWith(remind: true));
      }
      final plan =
          planRitualReminders(settings: s, today: const {}, now: morning);
      expect(plan.map((r) => r.id).toSet(), hasLength(plan.length));
    });
  });

  test('checklist rituals count ticked boxes', () {
    final wind = ritualFor(RitualKind.windDown);
    var v = 0;
    v = toggleTick(v, 0);
    v = toggleTick(v, 2);
    expect(stepsDone(wind, v), 2);
    expect(isTicked(v, 2), isTrue);
    v = toggleTick(v, 2);
    expect(isTicked(v, 2), isFalse);
    for (var i = 0; i < wind.checklist.length; i++) {
      v |= 1 << i;
    }
    expect(isDone(wind, v), isTrue);
    expect(isDone(ritualFor(RitualKind.water), 5), isFalse);
    expect(isDone(ritualFor(RitualKind.water), 6), isTrue);
  });

  test('breathing is 4 seconds in, 6 seconds out', () {
    expect(breathPhaseAt(Duration.zero).inhale, isTrue);
    expect(
        breathPhaseAt(const Duration(seconds: 2)).progress, closeTo(.5, 1e-9));
    expect(breathPhaseAt(const Duration(seconds: 4)).inhale, isFalse);
    expect(
        breathPhaseAt(const Duration(seconds: 7)).progress, closeTo(.5, 1e-9));
    expect(breathPhaseAt(const Duration(seconds: 10)).inhale, isTrue);
  });

  test('a different stretch routine on neighbouring days', () {
    final a = stretchFor(DateTime(2026, 12, 3)).$1;
    final b = stretchFor(DateTime(2026, 12, 4)).$1;
    expect(a, isNot(b));
  });

  test('settings survive a round trip and fill in defaults', () {
    final s = _remindWater(hour: 8);
    final back = RitualSettings.fromJson(s.toJson());
    expect(back[RitualKind.water].remind, isTrue);
    expect(back[RitualKind.water].hour, 8);
    final partial = RitualSettings.fromJson({
      'stretch': {'shown': false}
    });
    expect(partial[RitualKind.stretch].shown, isFalse);
    expect(
        partial[RitualKind.breathe].hour, ritualFor(RitualKind.breathe).hour);
  });

  group('RitualController', () {
    test('ticks are saved, and start fresh the next day', () async {
      var now = DateTime(2026, 12, 3, 9);
      final c = RitualController(clock: () => now);
      await c.load();
      await c.addWater(1);
      await c.addWater(1);
      await c.complete(RitualKind.stretch);

      final again = RitualController(clock: () => now);
      await again.load();
      expect(again.value(RitualKind.water), 2);
      expect(again.done(RitualKind.stretch), isTrue);
      expect(again.summary, (1, 5));

      now = DateTime(2026, 12, 4, 7);
      expect(again.value(RitualKind.water), 0);
      expect(again.summary, (0, 5));
    });

    test('finishing a ritual drops today\'s reminder', () async {
      final fake = FakeScheduler();
      final c = RitualController(
          reminders: fake, clock: () => DateTime(2026, 12, 3, 9));
      await c.load();
      final ok = await c.updatePref(RitualKind.water,
          c.settings[RitualKind.water].copyWith(remind: true));
      expect(ok, isTrue);
      expect(fake.asked, isTrue);
      expect(fake.last.first.when, DateTime(2026, 12, 3, 11));
      for (var i = 0; i < 6; i++) {
        await c.addWater(1);
      }
      expect(fake.last.first.when, DateTime(2026, 12, 4, 11));
    });

    test('says so when the phone blocks notifications', () async {
      final fake = FakeScheduler()..allow = false;
      final c = RitualController(reminders: fake);
      await c.load();
      expect(
          await c.updatePref(RitualKind.breathe,
              c.settings[RitualKind.breathe].copyWith(remind: true)),
          isFalse);
    });

    test('erasing everything clears rituals and their reminders', () async {
      final fake = FakeScheduler();
      final c = RitualController(
          reminders: fake, clock: () => DateTime(2026, 12, 3, 9));
      await c.load();
      await c.updatePref(RitualKind.water,
          c.settings[RitualKind.water].copyWith(remind: true));
      await c.addWater(3);
      await c.eraseAll();
      expect(c.value(RitualKind.water), 0);
      expect(c.settings[RitualKind.water].remind, isFalse);
      expect(fake.last, isEmpty);
    });
  });

  group('screens', () {
    Future<AppState> pumpRituals(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      final state = AppState();
      await state.load();
      await tester.pumpWidget(AppScope(
          state: state, child: const MaterialApp(home: RitualsScreen())));
      await tester.pump();
      return state;
    }

    testWidgets('quick-add water and tick a wind-down step', (tester) async {
      final state = await pumpRituals(tester);
      expect(find.text('0 of 5 today · any amount counts'), findsOneWidget);
      await tester.tap(find.byKey(const Key('water-quick-add')));
      await tester.pump();
      expect(find.text('1 of 6 glasses'), findsOneWidget);

      await tester.tap(find.byKey(const Key('ritual-windDown')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tick-windDown-0')));
      await tester.pump();
      expect(state.rituals.value(RitualKind.windDown), 1);
    });

    testWidgets('nourishing bites show the not-medical-advice note',
        (tester) async {
      await pumpRituals(tester);
      await tester.tap(find.byKey(const Key('ritual-nutrients')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('nutrient-note')), findsOneWidget);
      expect(
          find.textContaining("don't start iron supplements"), findsOneWidget);
    });

    testWidgets('a one-minute breathing session completes the ritual',
        (tester) async {
      final state = await pumpRituals(tester);
      await tester.tap(find.byKey(const Key('ritual-breathe')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('breathe-start')));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Breathe in…'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      expect(find.text('And out…'), findsOneWidget);
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(state.rituals.done(RitualKind.breathe), isTrue);
      expect(find.text('Lovely 💛'), findsOneWidget);
    });

    testWidgets('hiding a ritual takes it off the list', (tester) async {
      await pumpRituals(tester);
      await tester.tap(find.byKey(const Key('ritual-settings')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('show-stretch')));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('ritual-stretch')), findsNothing);
      expect(find.text('0 of 4 today · any amount counts'), findsOneWidget);
    });
  });
}
