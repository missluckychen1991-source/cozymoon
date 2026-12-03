import 'package:cozymoon/cycle/cycle_models.dart';
import 'package:cozymoon/cycle/forecast.dart';
import 'package:flutter_test/flutter_test.dart';

/// Builds logs with [days] bleeding days for each start date.
List<DayLog> periodsAt(List<DateTime> starts,
        {int days = 5, FlowLevel flow = FlowLevel.medium}) =>
    [
      for (final s in starts)
        for (var i = 0; i < days; i++) DayLog(date: addDays(s, i), flow: flow),
    ];

/// Start dates separated by [lengths], beginning at [first].
List<DateTime> startsFrom(DateTime first, List<int> lengths) {
  final out = [first];
  for (final l in lengths) {
    out.add(addDays(out.last, l));
  }
  return out;
}

void main() {
  final jan1 = DateTime(2026, 1, 1);

  group('periodsFromLogs', () {
    test('groups nearby bleeding days and ignores spotting', () {
      final logs = [
        DayLog(date: DateTime(2026, 3, 1), flow: FlowLevel.heavy),
        DayLog(date: DateTime(2026, 3, 2), flow: FlowLevel.medium),
        // a one-day gap is still the same period
        DayLog(date: DateTime(2026, 3, 4), flow: FlowLevel.light),
        DayLog(date: DateTime(2026, 3, 15), flow: FlowLevel.spotting),
        DayLog(date: DateTime(2026, 3, 29), flow: FlowLevel.medium),
      ];
      expect(periodsFromLogs(logs), [
        Period(DateTime(2026, 3, 1), DateTime(2026, 3, 4)),
        Period(DateTime(2026, 3, 29), DateTime(2026, 3, 29)),
      ]);
    });

    test('order of logs does not matter', () {
      final logs = periodsAt([jan1, addDays(jan1, 28)]).reversed;
      expect(periodsFromLogs(logs).length, 2);
    });
  });

  group('forecast', () {
    test('no logs means no forecast yet', () {
      final f = CycleForecaster.forecast(const [], today: jan1);
      expect(f.hasData, isFalse);
      expect(f.nextStart, isNull);
      expect(f.notes, isEmpty);
    });

    test('one period uses her typical length with a wide range', () {
      final f = CycleForecaster.forecast(periodsAt([jan1]),
          settings: const ForecastSettings(typicalCycleLength: 30),
          today: addDays(jan1, 10));
      expect(f.nextStart, addDays(jan1, 30));
      expect(f.cyclesUsed, 0);
      expect(f.confidence, Confidence.low);
      expect(f.spread, 5);
      expect(f.cycleDay, 11);
    });

    test('regular 28-day cycles give a confident, tight forecast', () {
      final starts = startsFrom(jan1, [28, 28, 28, 28, 28]);
      final today = addDays(starts.last, 3);
      final f = CycleForecaster.forecast(periodsAt(starts), today: today);
      expect(f.nextStart, addDays(starts.last, 28));
      expect(f.confidence, Confidence.high);
      expect(f.spread, 1);
      expect(f.earliest, addDays(starts.last, 27));
      expect(f.latest, addDays(starts.last, 29));
      expect(f.irregular, isFalse);
      expect(f.notes, isEmpty);
      expect(f.periodLength, 5);
      expect(f.onPeriod, isTrue);
    });

    test('recent cycles count more than older ones', () {
      // Older cycles 26 days, recent ones 32: the weighted average leans to 32.
      final starts = startsFrom(jan1, [26, 26, 26, 32, 32, 32]);
      final f = CycleForecaster.forecast(periodsAt(starts),
          today: addDays(starts.last, 1));
      expect(f.averageCycle, greaterThan(29)); // plain mean
      expect(f.averageCycle, closeTo(30.29, 0.01)); // (26*6 + 32*15) / 21
      expect(f.nextStart, addDays(starts.last, 30));
    });

    test('only the last 6 cycles are used', () {
      final starts = startsFrom(jan1, [40, 40, 40, 28, 28, 28, 28, 28, 28]);
      final f = CycleForecaster.forecast(periodsAt(starts),
          today: addDays(starts.last, 1));
      expect(f.averageCycle, 28);
      expect(f.cycleLengths, [28, 28, 28, 28, 28, 28]);
    });

    test('a skipped period does not drag the forecast out', () {
      final starts = startsFrom(jan1, [28, 29, 56, 28, 28]);
      final f = CycleForecaster.forecast(periodsAt(starts),
          today: addDays(starts.last, 1));
      expect(f.cyclesUsed, 4);
      expect(f.nextStart, addDays(starts.last, 28));
      // ...but it is still reflected in the irregular note.
      expect(f.notes.map((n) => n.kind), contains(NoteKind.irregular));
    });

    test('irregular cycles widen the range and lower confidence', () {
      final starts = startsFrom(jan1, [24, 35, 27, 38, 25]);
      final f = CycleForecaster.forecast(periodsAt(starts),
          today: addDays(starts.last, 1));
      expect(f.irregular, isTrue);
      expect(f.confidence, Confidence.low);
      expect(f.spread, greaterThanOrEqualTo(7));
      final note = f.notes.firstWhere((n) => n.kind == NoteKind.irregular);
      expect(note.body, contains('14 days'));
      expect(note.body, contains('doctor'));
    });

    test('perimenopause always gets at least a 5 day range', () {
      final starts = startsFrom(jan1, [28, 28, 28, 28]);
      final f = CycleForecaster.forecast(periodsAt(starts),
          settings: const ForecastSettings(lifeStage: LifeStage.perimenopause),
          today: addDays(starts.last, 1));
      expect(f.spread, 5);
    });

    test('fertile window sits before ovulation, 14 days before the period', () {
      final starts = startsFrom(jan1, [28, 28, 28, 28]);
      final f = CycleForecaster.forecast(periodsAt(starts),
          today: addDays(starts.last, 1));
      final next = f.nextStart!;
      expect(f.ovulation, addDays(next, -14));
      expect(f.fertileStart, addDays(f.earliest!, -19));
      expect(f.fertileEnd, addDays(f.latest!, -13));
      expect(f.fertileStart!.isAfter(starts.last.add(const Duration(days: 4))),
          isTrue);
    });

    test('no fertile window in menopause', () {
      final f = CycleForecaster.forecast(periodsAt([jan1]),
          settings: const ForecastSettings(lifeStage: LifeStage.menopause),
          today: addDays(jan1, 5));
      expect(f.fertileStart, isNull);
      expect(f.ovulation, isNull);
    });

    test('late periods are counted from the end of the range', () {
      final starts = startsFrom(jan1, [28, 28, 28, 28]);
      final f = CycleForecaster.forecast(periodsAt(starts),
          today: addDays(starts.last, 33));
      expect(f.latest, addDays(starts.last, 29));
      expect(f.daysLate, 4);
    });

    test('future logs are ignored', () {
      final logs = periodsAt([jan1, addDays(jan1, 28)]);
      final f = CycleForecaster.forecast(logs, today: addDays(jan1, 10));
      expect(f.lastStart, jan1);
    });
  });

  group('doctor notes', () {
    Set<NoteKind> kinds(Forecast f) => f.notes.map((n) => n.kind).toSet();

    test('three months without a period', () {
      final f =
          CycleForecaster.forecast(periodsAt([jan1]), today: addDays(jan1, 95));
      expect(kinds(f), contains(NoteKind.noPeriod90));
    });

    test('bleeding after a year without periods is urgent', () {
      final start = addDays(jan1, 400);
      final f = CycleForecaster.forecast([
        ...periodsAt([jan1]),
        ...periodsAt([start], days: 2)
      ], today: addDays(start, 3));
      final note =
          f.notes.firstWhere((n) => n.kind == NoteKind.postMenopausalBleeding);
      expect(note.urgent, isTrue);
      expect(f.notes.first.kind, NoteKind.postMenopausalBleeding);
    });

    test('any bleeding when she says she is in menopause is urgent', () {
      final f = CycleForecaster.forecast(periodsAt([jan1], days: 1),
          settings: const ForecastSettings(lifeStage: LifeStage.menopause),
          today: addDays(jan1, 2));
      expect(kinds(f), contains(NoteKind.postMenopausalBleeding));
    });

    test('periods closer than 24 days', () {
      final starts = startsFrom(jan1, [21, 22, 21]);
      final f = CycleForecaster.forecast(periodsAt(starts),
          today: addDays(starts.last, 1));
      expect(kinds(f), contains(NoteKind.frequent));
    });

    test('long gaps mention perimenopause at 60+ days', () {
      final starts = startsFrom(jan1, [45, 62, 50]);
      final f = CycleForecaster.forecast(periodsAt(starts),
          today: addDays(starts.last, 1));
      final note = f.notes.firstWhere((n) => n.kind == NoteKind.longGaps);
      expect(note.body, contains('60+'));
    });

    test('bleeding longer than 8 days', () {
      final f = CycleForecaster.forecast(periodsAt([jan1], days: 10),
          today: addDays(jan1, 15));
      expect(kinds(f), contains(NoteKind.longPeriod));
    });

    test('very heavy flow on 2+ days', () {
      final logs = periodsAt([jan1]);
      logs[0] = DayLog(date: jan1, flow: FlowLevel.veryHeavy);
      logs[1] = DayLog(date: addDays(jan1, 1), flow: FlowLevel.veryHeavy);
      final f = CycleForecaster.forecast(logs, today: addDays(jan1, 8));
      expect(kinds(f), contains(NoteKind.heavyFlow));
    });

    test('strong pain in two periods', () {
      final starts = startsFrom(jan1, [28]);
      final logs = periodsAt(starts);
      for (final s in starts) {
        final i = logs.indexWhere((l) => l.date == s);
        logs[i] = logs[i].copyWith(pain: 8);
      }
      final f = CycleForecaster.forecast(logs, today: addDays(starts.last, 6));
      expect(kinds(f), contains(NoteKind.severePain));
    });

    test('one painful period alone is not flagged', () {
      final logs = periodsAt([jan1]);
      logs[0] = logs[0].copyWith(pain: 9);
      final f = CycleForecaster.forecast(logs, today: addDays(jan1, 6));
      expect(kinds(f), isNot(contains(NoteKind.severePain)));
    });

    test('spotting between periods', () {
      final logs = [
        ...periodsAt([jan1, addDays(jan1, 28)]),
        DayLog(date: addDays(jan1, 12), flow: FlowLevel.spotting),
        DayLog(date: addDays(jan1, 14), flow: FlowLevel.spotting),
      ];
      final f = CycleForecaster.forecast(logs, today: addDays(jan1, 30));
      expect(kinds(f), contains(NoteKind.spotting));
    });

    test('regular cycles get no notes', () {
      final starts = startsFrom(jan1, [27, 29, 28, 30, 28]);
      final f = CycleForecaster.forecast(periodsAt(starts),
          today: addDays(starts.last, 1));
      expect(f.notes, isEmpty);
    });
  });

  test('DayLog JSON round trip', () {
    final log = DayLog(
      date: DateTime(2026, 5, 9),
      flow: FlowLevel.heavy,
      symptoms: {Symptom.cramps, Symptom.hotFlash},
      moods: {Mood.teary},
      pain: 6,
      note: 'hot water bottle day',
    );
    final back = DayLog.fromJson(log.toJson())!;
    expect(back.key, '2026-05-09');
    expect(back.flow, FlowLevel.heavy);
    expect(back.symptoms, {Symptom.cramps, Symptom.hotFlash});
    expect(back.moods, {Mood.teary});
    expect(back.pain, 6);
    expect(back.note, 'hot water bottle day');
  });
}
