import 'package:cozymoon/cycle/cycle_models.dart';
import 'package:cozymoon/cycle/forecast.dart';
import 'package:cozymoon/insights/patterns.dart';
import 'package:cozymoon/insights/perimenopause.dart';
import 'package:cozymoon/insights/phase_map.dart';
import 'package:cozymoon/insights/self_care.dart';
import 'package:cozymoon/insights/visit_pdf.dart';
import 'package:cozymoon/insights/visit_summary.dart';
import 'package:cozymoon/models/cycle.dart' show Phase;
import 'package:flutter_test/flutter_test.dart';

/// Start dates separated by [lengths], beginning at [first].
List<DateTime> startsFrom(DateTime first, List<int> lengths) {
  final out = [first];
  for (final l in lengths) {
    out.add(addDays(out.last, l));
  }
  return out;
}

/// Bleeding days for each start, plus extra logs merged in by date.
List<DayLog> build(List<DateTime> starts,
    {int days = 5, List<DayLog> extra = const []}) {
  final byKey = <String, DayLog>{};
  for (final s in starts) {
    for (var i = 0; i < days; i++) {
      final d = addDays(s, i);
      byKey[dayKey(d)] = DayLog(date: d, flow: FlowLevel.medium);
    }
  }
  for (final e in extra) {
    final old = byKey[e.key];
    byKey[e.key] = old == null
        ? e
        : DayLog(
            date: e.date,
            flow: e.flow != FlowLevel.none ? e.flow : old.flow,
            symptoms: {...old.symptoms, ...e.symptoms},
            moods: {...old.moods, ...e.moods},
            pain: e.pain ?? old.pain);
  }
  return byKey.values.toList();
}

void main() {
  final jan1 = DateTime(2026, 1, 1);
  final regular = startsFrom(jan1, [28, 28, 28, 28]); // 5 periods

  group('phaseOn', () {
    final periods = periodsFromLogs(build(regular));

    test('maps days to phases from her real cycles', () {
      expect(phaseOn(DateTime(2026, 1, 3), periods)!.phase, Phase.menstrual);
      expect(phaseOn(DateTime(2026, 1, 3), periods)!.cycleDay, 3);
      expect(phaseOn(DateTime(2026, 1, 9), periods)!.phase, Phase.follicular);
      expect(phaseOn(DateTime(2026, 1, 14), periods)!.phase, Phase.ovulation);
      expect(phaseOn(DateTime(2026, 1, 20), periods)!.phase, Phase.luteal);
      final pre = phaseOn(DateTime(2026, 1, 26), periods)!;
      expect(pre.phase, Phase.lateLuteal);
      expect(pre.daysBeforeNext, 3);
    });

    test('unknown before the first period and after the latest bleed', () {
      expect(phaseOn(DateTime(2025, 12, 30), periods), isNull);
      final last = periods.last;
      expect(phaseOn(addDays(last.end, 1), periods), isNull);
      expect(phaseOn(last.start, periods)!.phase, Phase.menstrual);
    });

    test('very long cycles only keep their period days', () {
      final p = periodsFromLogs(build([jan1, addDays(jan1, 80)]));
      expect(phaseOn(addDays(jan1, 40), p), isNull);
      expect(phaseOn(addDays(jan1, 1), p)!.phase, Phase.menstrual);
    });

    test('current phase from the forecast', () {
      expect(currentPhase(cycleDay: 2, cycleLength: 28, onPeriod: true),
          Phase.menstrual);
      expect(currentPhase(cycleDay: 26, cycleLength: 28, onPeriod: false),
          Phase.lateLuteal);
      expect(currentPhase(cycleDay: 33, cycleLength: 28, onPeriod: false),
          Phase.lateLuteal);
      expect(currentPhase(cycleDay: 3, cycleLength: 28, onPeriod: false),
          Phase.follicular);
      expect(currentPhase(cycleDay: null, cycleLength: 28, onPeriod: false),
          isNull);
    });
  });

  group('findPatterns', () {
    final today = DateTime(2026, 5, 10);

    test('low mood 3 days before each period', () {
      final logs = build(regular, extra: [
        for (final s in regular.skip(1))
          DayLog(date: addDays(s, -3), moods: {Mood.low}),
      ]);
      final found = findPatterns(logs, periodsFromLogs(logs), today: today);
      final low = found.firstWhere((p) => p.thing.id == 'mood.low');
      expect(low.phase, Phase.lateLuteal);
      expect(low.typicalDaysBefore, 3);
      expect(low.cycles, 4);
      expect(low.message,
          'Low mood tends to show up about 3 days before your period.');
      expect(
          low.nextExpected(DateTime(2026, 5, 27), null), DateTime(2026, 5, 24));
    });

    test('cramps on the first day of the period', () {
      final logs = build(regular, extra: [
        for (final s in regular) DayLog(date: s, symptoms: {Symptom.cramps}),
      ]);
      final found = findPatterns(logs, periodsFromLogs(logs), today: today);
      final cramps = found.firstWhere((p) => p.thing.id == 'symptom.cramps');
      expect(cramps.phase, Phase.menstrual);
      expect(cramps.typicalCycleDay, 1);
      expect(cramps.message, contains('first day of your period'));
    });

    test('one cycle is not a pattern', () {
      final logs = build(regular, extra: [
        for (var i = 20; i < 25; i++)
          DayLog(date: addDays(jan1, i), symptoms: {Symptom.headache}),
      ]);
      final found = findPatterns(logs, periodsFromLogs(logs), today: today);
      expect(found.where((p) => p.thing.id == 'symptom.headache'), isEmpty);
    });

    test('scattered symptoms are not a pattern', () {
      final logs = build(regular, extra: [
        DayLog(date: DateTime(2026, 1, 2), symptoms: {Symptom.tired}),
        DayLog(date: DateTime(2026, 1, 13), symptoms: {Symptom.tired}),
        DayLog(date: DateTime(2026, 2, 22), symptoms: {Symptom.tired}),
        DayLog(date: DateTime(2026, 3, 9), symptoms: {Symptom.tired}),
        DayLog(date: DateTime(2026, 3, 30), symptoms: {Symptom.tired}),
      ]);
      final found = findPatterns(logs, periodsFromLogs(logs), today: today);
      expect(found.where((p) => p.thing.id == 'symptom.tired'), isEmpty);
    });

    test('strong pain counts as its own thing', () {
      final logs = build(regular, extra: [
        for (final s in regular) DayLog(date: addDays(s, 1), pain: 7),
      ]);
      final found = findPatterns(logs, periodsFromLogs(logs), today: today);
      final pain = found.firstWhere((p) => p.thing.id == 'pain.strong');
      expect(pain.message, contains('around day 2 of your period'));
    });
  });

  test('monthly trend counts each month, oldest first', () {
    final logs = build(regular, extra: [
      DayLog(date: DateTime(2026, 3, 3), symptoms: {Symptom.hotFlash}, pain: 4),
      DayLog(date: DateTime(2026, 3, 4), moods: {Mood.anxious}, pain: 6),
      DayLog(date: DateTime(2026, 3, 20), symptoms: {Symptom.poorSleep}),
    ]);
    final trend = monthlyTrend(logs, today: DateTime(2026, 4, 15), months: 3);
    expect(trend.map((m) => m.month.month), [2, 3, 4]);
    final march = trend[1];
    expect(march.bleedingDays, 7); // end of the Feb 26 period too
    expect(march.hotFlashDays, 1);
    expect(march.lowMoodDays, 1);
    expect(march.poorSleepDays, 1);
    expect(march.averagePain, 5);
    expect(march.topSymptoms.first, Symptom.hotFlash);
    expect(trend[0].averagePain, isNull);
  });

  group('perimenopause report', () {
    test('steady cycles show no signs', () {
      final logs = build(regular);
      final r = PerimenopauseReport.from(logs, periodsFromLogs(logs),
          today: DateTime(2026, 5, 10));
      expect(r.sign, TransitionSign.none);
      expect(r.drift, 0);
      expect(r.worthMentioning, isFalse);
      expect(r.tips.first.title, contains('Changing cycles'));
    });

    test('cycle lengths swinging by 7+ days are an early sign', () {
      final starts = startsFrom(jan1, [27, 28, 36, 26, 35, 25]);
      final logs = build(starts);
      final r = PerimenopauseReport.from(logs, periodsFromLogs(logs),
          today: addDays(starts.last, 10));
      expect(r.bigSwings, greaterThanOrEqualTo(2));
      expect(r.sign, TransitionSign.earlyChanges);
      expect(r.worthMentioning, isTrue);
    });

    test('drift shows cycles getting longer', () {
      final starts = startsFrom(jan1, [26, 26, 26, 33, 33, 33]);
      final logs = build(starts);
      final r = PerimenopauseReport.from(logs, periodsFromLogs(logs),
          today: addDays(starts.last, 3));
      expect(r.drift, 7);
      expect(r.driftSummary, contains('7 days longer'));
    });

    test('a 60+ day gap counts as a skipped period', () {
      final starts = startsFrom(jan1, [28, 70, 30]);
      final logs = build(starts);
      final r = PerimenopauseReport.from(logs, periodsFromLogs(logs),
          today: addDays(starts.last, 5));
      expect(r.skippedPeriods, 1);
      expect(r.sign, TransitionSign.laterChanges);
      expect(r.tips.map((t) => t.title), contains('Skipped periods'));
    });

    test('a current gap of 60+ days counts too', () {
      final logs = build([jan1]);
      final r = PerimenopauseReport.from(logs, periodsFromLogs(logs),
          today: addDays(jan1, 65));
      expect(r.skippedPeriods, 1);
      expect(r.daysSinceLastPeriod, 65);
    });

    test('hot flash trend and tips', () {
      final today = DateTime(2026, 5, 31);
      final logs = build(regular, extra: [
        for (var i = 0; i < 6; i++)
          DayLog(
              date: addDays(today, -i * 2),
              symptoms: {Symptom.hotFlash, Symptom.poorSleep}),
        DayLog(date: addDays(today, -40), symptoms: {Symptom.hotFlash}),
      ]);
      final r =
          PerimenopauseReport.from(logs, periodsFromLogs(logs), today: today);
      expect(r.hotFlashes.recent, 6);
      expect(r.hotFlashes.previous, 1);
      expect(r.hotFlashes.trend, Trend.up);
      expect(r.sleep.trend, Trend.up);
      expect(r.nightSweats.trend, Trend.none);
      expect(r.worthMentioning, isTrue);
      final titles = r.tips.map((t) => t.title);
      expect(titles, contains('Hot flashes and night sweats'));
      expect(titles, contains('Wobbly sleep'));
    });
  });

  group('self-care', () {
    test('period days offer iron, heat or yoga plus a calm video', () {
      for (var seed = 0; seed < 6; seed++) {
        final ideas = selfCareFor(Phase.menstrual, seed: seed);
        expect(ideas, hasLength(3));
        expect(ideas.last.action, SelfCareAction.calmVideos);
        expect(ideas.map((i) => i.id).toSet(), hasLength(3));
      }
      final all = {
        for (var seed = 0; seed < 6; seed++)
          ...selfCareFor(Phase.menstrual, seed: seed).map((i) => i.id)
      };
      expect(all, containsAll(['iron-foods', 'heat-pad', 'gentle-yoga']));
    });

    test('pre-period days include an early night', () {
      final all = {
        for (var seed = 0; seed < 6; seed++)
          ...selfCareFor(Phase.lateLuteal, seed: seed).map((i) => i.id)
      };
      expect(all, contains('early-sleep'));
    });

    test('perimenopause mode mixes in a midlife idea', () {
      final ideas =
          selfCareFor(Phase.luteal, perimenopause: true, seed: 1, count: 4);
      expect(ideas, hasLength(4));
      expect(ideas.first, perimenopauseSelfCare[1]);
      expect(ideas.last.action, SelfCareAction.calmVideos);
    });

    test('works before any cycle is logged', () {
      expect(selfCareFor(null), hasLength(3));
      expect(phaseCareHeadline(null), 'Cozy ideas for today');
    });
  });

  group('flags', () {
    test('a short light bleed mid-cycle is flagged', () {
      final logs = build(regular, extra: [
        DayLog(date: DateTime(2026, 4, 9), flow: FlowLevel.light),
        DayLog(date: DateTime(2026, 4, 10), flow: FlowLevel.light),
      ]);
      final f = CycleForecaster.forecast(logs, today: DateTime(2026, 4, 20));
      expect(f.notes.map((n) => n.kind), contains(NoteKind.bleedingBetween));
    });

    test('a normal period is not flagged as bleeding between', () {
      final f = CycleForecaster.forecast(build(regular),
          today: DateTime(2026, 4, 20));
      expect(f.notes.map((n) => n.kind),
          isNot(contains(NoteKind.bleedingBetween)));
    });

    test('every note kind has a question for the doctor', () {
      for (final k in NoteKind.values) {
        expect(questionFor(k), endsWith('?'));
      }
    });
  });

  group('doctor visit summary', () {
    final today = DateTime(2026, 5, 10);
    final logs = build(regular, extra: [
      for (final s in regular)
        DayLog(date: addDays(s, 1), symptoms: {Symptom.cramps}, pain: 8),
      for (final s in regular)
        DayLog(date: addDays(s, 2), flow: FlowLevel.veryHeavy),
      for (final s in regular)
        DayLog(date: addDays(s, 3), flow: FlowLevel.veryHeavy),
    ]);
    final periods = periodsFromLogs(logs);
    final f = CycleForecaster.forecast(logs, today: today);

    test('has the overview, flags, patterns and questions', () {
      final s = buildVisitSummary(
          forecast: f,
          periods: periods,
          logs: logs,
          lifeStage: LifeStage.perimenopause,
          today: today);
      final text = s.toText();
      printOnFailure(text);
      expect(text, contains('Not a medical record'));
      expect(text, contains('CYCLE OVERVIEW'));
      expect(text, contains('Very heavy flow'));
      expect(text, contains('Strong period pain'));
      expect(text, contains('2 very heavy days'));
      expect(text, contains('worst pain 8/10'));
      expect(text, contains('PERIMENOPAUSE SIGNS'));
      expect(text, contains('PATTERNS NOTICED'));
      expect(text, contains('Could you check my iron'));
      // Plain text only, so it prints in any app and in the PDF font.
      expect(text.runes.every((r) => r < 128), isTrue);
    });

    test('empty tracker still makes a summary', () {
      final s = buildVisitSummary(
          forecast: CycleForecaster.forecast(const [], today: today),
          periods: const [],
          logs: const [],
          lifeStage: LifeStage.notSure,
          today: today);
      expect(s.toText(), contains('No periods logged yet.'));
    });

    test('exports as a PDF', () async {
      final s = buildVisitSummary(
          forecast: f,
          periods: periods,
          logs: logs,
          lifeStage: LifeStage.cycling,
          today: today);
      final bytes = await visitSummaryPdf(s);
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
      expect(bytes.length, greaterThan(1000));
    });
  });
}
