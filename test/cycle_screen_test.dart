import 'package:cozymoon/app_state.dart';
import 'package:cozymoon/cycle/cycle_models.dart';
import 'package:cozymoon/cycle/cycle_store.dart';
import 'package:cozymoon/main.dart';
import 'package:cozymoon/models/profile.dart';
import 'package:cozymoon/services/profile_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<(CozyMoonApp, AppState)> _app(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  await ProfileStore().save(const Profile(onboarded: true));
  final state = AppState(cycleTracker: CycleController(clock: DateTime.now));
  await state.load();
  return (CozyMoonApp(state: state), state);
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('log a period, see a forecast and log symptoms', (tester) async {
    final (app, state) = await _app(tester);
    await tester.pumpWidget(app);
    await tester.tap(find.text('Cycle'));
    await _settle(tester);
    expect(find.text("Let's get to know your rhythm"), findsOneWidget);

    await tester.tap(find.byKey(const Key('period-started')));
    await _settle(tester);
    expect(find.text('Period day 1 🩸'), findsOneWidget);
    expect(find.byKey(const Key('forecast-confidence')), findsOneWidget);

    // Log how today feels.
    await tester.tap(find.byKey(const Key('log-today')));
    await _settle(tester);
    await tester.tap(find.text('Cramps'));
    await tester.tap(find.text('😌 Calm'));
    await tester.ensureVisible(find.text('Hot flash'));
    await tester.tap(find.text('Hot flash'));
    await tester.ensureVisible(find.byKey(const Key('save-day')));
    await tester.tap(find.byKey(const Key('save-day')));
    await _settle(tester);

    final log = state.cycleTracker.logFor(state.cycleTracker.today)!;
    expect(log.flow.isBleeding, isTrue);
    expect(log.symptoms, {Symptom.cramps, Symptom.hotFlash});
    expect(log.moods, {Mood.calm});

    // Home picks up the new cycle day.
    await tester.tap(find.text('Home'));
    await _settle(tester);
    expect(find.textContaining('Day 1'), findsOneWidget);
  });

  testWidgets('settings: reminders, checkups and delete', (tester) async {
    final (app, state) = await _app(tester);
    await tester.pumpWidget(app);
    await tester.tap(find.text('Cycle'));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('period-started')));
    await _settle(tester);

    await tester.tap(find.byKey(const Key('cycle-settings')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('stage-perimenopause')));
    await _settle(tester);
    expect(state.cycleTracker.settings.lifeStage, LifeStage.perimenopause);

    await tester.ensureVisible(find.byKey(const Key('remind-log')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('remind-log')));
    await _settle(tester);
    expect(state.cycleTracker.settings.reminders.logToday, isTrue);

    await tester.ensureVisible(find.byKey(const Key('open-screenings')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('open-screenings')));
    await _settle(tester);
    expect(find.text('🩺 Yearly checkup'), findsOneWidget);
    await tester.tap(find.descendant(
        of: find.byKey(const Key('screening-checkup')),
        matching: find.text('Done today')));
    await _settle(tester);
    final checkup = state.cycleTracker.settings.screenings
        .firstWhere((s) => s.id == 'checkup');
    expect(checkup.enabled, isTrue);
    expect(checkup.due!.year, state.cycleTracker.today.year + 1);
    await tester.pageBack();
    await _settle(tester);

    await tester.ensureVisible(find.byKey(const Key('erase-cycle')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('erase-cycle')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('confirm-erase')));
    await _settle(tester);
    expect(state.cycleTracker.logs, isEmpty);
  });
}
