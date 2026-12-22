import 'package:cozymoon/app_state.dart';
import 'package:cozymoon/cycle/cycle_models.dart';
import 'package:cozymoon/cycle/cycle_store.dart';
import 'package:cozymoon/cycle/forecast.dart';
import 'package:cozymoon/cycle/reminders.dart';
import 'package:cozymoon/insights/visit_summary.dart';
import 'package:cozymoon/main.dart';
import 'package:cozymoon/models/cycle.dart';
import 'package:cozymoon/models/profile.dart';
import 'package:cozymoon/models/tea.dart';
import 'package:cozymoon/services/friend_service.dart';
import 'package:cozymoon/services/profile_store.dart';
import 'package:cozymoon/services/safety.dart';
import 'package:cozymoon/services/tea_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app on the worst days: long, heavy, very painful periods.

final start = DateTime(2026, 9, 1);

List<DayLog> bleed(int offset, int days,
        {FlowLevel flow = FlowLevel.medium, int? pain}) =>
    [
      for (var i = 0; i < days; i++)
        DayLog(date: addDays(start, offset + i), flow: flow, pain: pain),
    ];

Forecast on(int day, List<DayLog> logs) =>
    CycleForecaster.forecast(logs, today: addDays(start, day));

Set<NoteKind> kinds(Forecast f) => {for (final n in f.notes) n.kind};

class PhoneScheduler implements ReminderScheduler {
  PhoneScheduler({required this.says});

  /// What she answers in the phone's own pop-up.
  final bool says;
  bool allowed = false;
  int asked = 0;
  List<PlannedReminder> last = [];

  @override
  Future<bool> notificationsAllowed() async => allowed;
  @override
  Future<bool> requestPermission() async {
    asked++;
    return allowed = says;
  }

  @override
  Future<void> schedule(List<PlannedReminder> reminders) async =>
      last = reminders;
  @override
  Future<void> cancelAll() async => last = [];
}

Future<AppState> stateOn(int day, List<DayLog> logs,
    {ReminderScheduler? reminders}) async {
  final state = AppState(
      cycleTracker: CycleController(
          clock: () => addDays(start, day), reminders: reminders));
  await ProfileStore().save(const Profile(onboarded: true));
  await state.load();
  for (final l in logs) {
    await state.cycleTracker.saveDay(l);
  }
  return state;
}

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

Future<void> open(WidgetTester tester, AppState state) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(CozyMoonApp(state: state));
  await settle(tester);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Home mode follows the tracker', () {
    test('day 7 of bleeding is a cocoon day', () async {
      final s = await stateOn(6, bleed(0, 7));
      expect(s.cycle.day, 7);
      expect(s.cycle.phase, Phase.menstrual);
      expect(s.cycle.mode, Mode.cozyCocoon);
    });

    test('a late period does not restart the count', () async {
      final s = await stateOn(38, bleed(0, 5));
      expect(s.cycle.day, 39);
      expect(s.cycle.mode, Mode.cozyCocoon);
    });

    test('strong pain mid-cycle is a cocoon day, a good day is not', () async {
      final s = await stateOn(10, bleed(0, 5));
      expect(s.cycle.mode, Mode.mainCharacter);
      await s.cycleTracker.saveDay(DayLog(date: addDays(start, 10), pain: 8));
      expect(s.cycle.mode, Mode.cozyCocoon);
    });
  });

  group('forecast and notes', () {
    test('still on her period on day 12 and day 40 of nonstop bleeding', () {
      for (final day in [12, 40]) {
        final f = on(day - 1, bleed(0, day));
        expect(f.onPeriod, isTrue);
        expect(f.daysLate, 0);
        final note = f.notes.firstWhere((n) => n.kind == NoteKind.longPeriod);
        expect(note.title, 'Day $day of bleeding');
        expect(note.urgent, isTrue);
      }
    });

    test('a finished long period is not urgent', () {
      final f = on(20, bleed(0, 10));
      final note = f.notes.firstWhere((n) => n.kind == NoteKind.longPeriod);
      expect(note.urgent, isFalse);
      expect(f.onPeriod, isFalse);
    });

    test('the first severe day is answered at once, only that day', () {
      final logs = bleed(0, 1, pain: 10);
      expect(kinds(on(0, logs)), {NoteKind.hardDay});
      expect(kinds(on(1, logs)), isEmpty);
      expect(kinds(on(0, bleed(0, 1, pain: 6))), isEmpty);
      expect(kinds(on(0, bleed(0, 1, flow: FlowLevel.veryHeavy))),
          {NoteKind.hardDay});
    });

    test('three heavy days count as heavy bleeding, two do not', () {
      expect(kinds(on(9, bleed(0, 3, flow: FlowLevel.heavy))),
          contains(NoteKind.heavyFlow));
      expect(kinds(on(9, bleed(0, 2, flow: FlowLevel.heavy))),
          isNot(contains(NoteKind.heavyFlow)));
    });

    test('severe pain between periods is noticed', () {
      final logs = [
        ...bleed(0, 5),
        ...bleed(28, 5),
        for (final d in [14, 15]) DayLog(date: addDays(start, d), pain: 8),
      ];
      expect(kinds(on(35, logs)), contains(NoteKind.painBetween));
    });

    test('pain just before a period is period pain', () {
      final logs = [
        ...bleed(0, 5),
        for (final d in [26, 27]) DayLog(date: addDays(start, d), pain: 9),
      ];
      expect(kinds(on(28, logs)), isNot(contains(NoteKind.painBetween)));
      expect(kinds(on(30, [...logs, ...bleed(28, 3)])),
          isNot(contains(NoteKind.painBetween)));
    });

    test('doctor summary reports the pain before bleeding starts', () {
      final logs = [
        DayLog(date: addDays(start, 9), pain: 9),
        ...bleed(10, 5, pain: 4),
      ];
      final text = buildVisitSummary(
        forecast: on(20, logs),
        periods: periodsFromLogs(logs),
        logs: logs,
        lifeStage: LifeStage.cycling,
        today: addDays(start, 20),
      ).toText();
      expect(text, contains('worst pain 9/10'));
    });
  });

  group('urgent physical signs', () {
    test('are recognised', () {
      for (final t in [
        "I'm soaking a pad every hour and I just fainted",
        'soaked through a tampon in an hour',
        'changing my pad every hour',
        'I passed out in the shower',
        'feeling really faint',
        'I think I might pass out',
        'the bleeding won\u2019t stop',
        "I can't stop throwing up",
        'this is the worst pain of my life',
      ]) {
        expect(Safety.needsUrgentCare(t), isTrue, reason: t);
      }
    });

    test('everyday complaints are not', () {
      for (final t in [
        'Period cramps suck',
        'I change my pad every 4 hours',
        'These cramps are killing me',
        'My flow is heavy today',
        "I can't stop crying",
        'I cannot stop thinking about work',
        'a faint smell of tea',
      ]) {
        expect(Safety.needsUrgentCare(t), isFalse, reason: t);
      }
    });

    test('get a serious answer in chat and at the Tea Table', () async {
      const text = 'soaking a pad every hour and I fainted';
      // Even with no messages left today and no connection.
      final reply = await FriendService(dailyLimit: 0).reply(
          message: text,
          history: const [],
          profile: const Profile(),
          cycle: CycleStatus.unknown);
      expect(reply.text, Safety.urgentText);
      expect(reply.suggestions, isEmpty);
      final tea = await TeaService()
          .privateAnswer(text, TeaTag.period, const Profile());
      expect(tea.friendNote, Safety.urgentText);
    });
  });

  group('erase and dark mode', () {
    test('erase leaves nothing behind', () async {
      final s = await stateOn(3, bleed(0, 3));
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('cozymoon.chat.v1', '[{"f":false,"t":"secret"}]');
      await prefs.setStringList('cozymoon.tea.mine.v1', ['x']);
      await s.toggleNight();
      await s.reset();
      expect(prefs.getKeys().where((k) => k.startsWith('cozymoon.')), isEmpty);
      expect(s.nightMode, isFalse);
    });

    test('dark mode survives a restart', () async {
      final s = await stateOn(3, const []);
      await s.toggleNight();
      final again = AppState();
      await again.load();
      expect(again.nightMode, isTrue);
    });

    testWidgets('erase asks first', (tester) async {
      final s = await stateOn(3, bleed(0, 3));
      await open(tester, s);
      await tester.tap(find.byTooltip('Settings'));
      await settle(tester);
      await tester.scrollUntilVisible(find.byKey(const Key('erase-all')), 200,
          scrollable: find.byType(Scrollable).last);
      await tester.tap(find.byKey(const Key('erase-all')));
      await settle(tester);
      await tester.tap(find.text('Keep my data'));
      await settle(tester);
      expect(s.cycleTracker.logs, isNotEmpty);

      await tester.tap(find.byKey(const Key('erase-all')));
      await settle(tester);
      await tester.tap(find.byKey(const Key('erase-all-confirm')));
      await settle(tester);
      expect(s.cycleTracker.logs, isEmpty);
      expect(s.profile.onboarded, isFalse);
    });
  });

  testWidgets('closing the log without Save keeps it, and Undo restores',
      (tester) async {
    final s = await stateOn(0, bleed(0, 1));
    await open(tester, s);
    await tester.tap(find.text('Cycle'));
    await settle(tester);
    await tester.tap(find.byKey(const Key('log-today')));
    await settle(tester);
    expect(find.text('Flow'), findsOneWidget);
    await tester.tap(find.byKey(const Key('flow-veryHeavy')));
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(s.cycleTracker.logFor(start)!.flow, FlowLevel.veryHeavy);
    expect(find.byKey(const Key('note-hardDay')), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(s.cycleTracker.logFor(start)!.flow, FlowLevel.medium);
  });

  group('reminder permission', () {
    testWidgets('is offered once a period is logged; yes turns it on',
        (tester) async {
      final phone = PhoneScheduler(says: true);
      final s = await stateOn(6, bleed(0, 5), reminders: phone);
      await open(tester, s);
      await tester.tap(find.text('Cycle'));
      await settle(tester);
      expect(phone.asked, 0);
      final yes = find.byKey(const Key('reminder-offer-yes'));
      await tester.ensureVisible(yes);
      await settle(tester);
      await tester.tap(yes);
      await settle(tester);
      expect(phone.asked, 1);
      expect(find.byKey(const Key('reminder-offer')), findsNothing);
      expect(s.cycleTracker.settings.reminders.periodSoon, isTrue);
      expect(phone.last, isNotEmpty);
    });

    test('a no from the phone switches the reminder off', () async {
      final phone = PhoneScheduler(says: false);
      final s = await stateOn(6, bleed(0, 5), reminders: phone);
      await pumpEventQueue();
      expect(s.cycleTracker.shouldOfferReminders, isTrue);
      expect(await s.cycleTracker.acceptReminders(), isFalse);
      expect(s.cycleTracker.settings.reminders.periodSoon, isFalse);
      expect(s.cycleTracker.shouldOfferReminders, isFalse);
    });
  });
}
