import 'package:cozymoon/app_state.dart';
import 'package:cozymoon/cycle/cycle_models.dart';
import 'package:cozymoon/cycle/cycle_store.dart';
import 'package:cozymoon/main.dart';
import 'package:cozymoon/models/profile.dart';
import 'package:cozymoon/screens/insights_screen.dart';
import 'package:cozymoon/services/profile_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

final _insightsList = find.descendant(
    of: find.byType(InsightsScreen), matching: find.byType(ListView));

Future<void> _tap(WidgetTester tester, Key key, {double dy = -200}) async {
  if (find.byKey(key).evaluate().isEmpty) {
    await tester.dragUntilVisible(
        find.byKey(key), _insightsList, Offset(0, dy));
  }
  await tester.ensureVisible(find.byKey(key));
  await tester.pump();
  await tester.tap(find.byKey(key));
  await _settle(tester);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('patterns, perimenopause mode, summary and self-care',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map)['text'] as String);
      }
      return null;
    });

    // Today is day 10 of a regular 28-day cycle, with low mood logged
    // 3 days before each of the last four periods.
    final today = DateTime(2026, 5, 2);
    await ProfileStore().save(const Profile(onboarded: true));
    final tracker = CycleController(clock: () => today);
    final state = AppState(cycleTracker: tracker);
    await state.load();
    final first = DateTime(2026, 1, 1);
    for (var c = 0; c < 5; c++) {
      final start = addDays(first, c * 28);
      await tracker.logPeriod(start, addDays(start, 4));
      if (c > 0) {
        await tracker
            .saveDay(DayLog(date: addDays(start, -3), moods: {Mood.low}));
      }
    }
    await tracker.saveDay(
        DayLog(date: addDays(today, -1), symptoms: {Symptom.hotFlash}));

    await tester.pumpWidget(CozyMoonApp(state: state));
    await tester.tap(find.text('Cycle'));
    await _settle(tester);
    expect(find.byKey(const Key('self-care-card')), findsOneWidget);

    await _tap(tester, const Key('open-insights'));
    expect(find.text('My Patterns ✨'), findsOneWidget);
    expect(
        find.text('Low mood tends to show up about 3 days before your period.'),
        findsOneWidget);
    expect(find.textContaining('Next likely around May 18'), findsOneWidget);

    // Monthly trend can switch what it shows.
    await _tap(tester, const Key('metric-lowMood'));
    expect(find.byKey(const Key('trend-card')), findsOneWidget);

    // Perimenopause mode.
    await _tap(tester, const Key('peri-mode'));
    expect(tracker.settings.lifeStage, LifeStage.perimenopause);
    await tester.dragUntilVisible(find.text("What's normal at this stage"),
        _insightsList, const Offset(0, -200));
    expect(find.text('Hot flashes and night sweats'), findsOneWidget);

    // Doctor-visit summary.
    await _tap(tester, const Key('open-visit-summary'));
    expect(find.text('Doctor-visit summary 🩺'), findsOneWidget);
    await _tap(tester, const Key('copy-visit-text'));
    expect(copied.single, contains('CYCLE OVERVIEW'));
    expect(copied.single, contains('Perimenopause (cycles changing)'));
    await tester.tapAt(const Offset(10, 10)); // close the sheet
    await _settle(tester);
    expect(find.text('Doctor-visit summary 🩺'), findsNothing);

    // A calm video idea leads to the Cozy Nook.
    await _tap(tester, const Key('care-calm-videos'), dy: 300);
    expect(find.text('My Patterns ✨'), findsNothing);
    expect(find.text('Cozy Nook 🛋️'), findsOneWidget);
  });
}
