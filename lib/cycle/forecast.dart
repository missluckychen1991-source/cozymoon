import 'dart:math' as math;

import 'cycle_models.dart';

/// Turns what she logged into an honest forecast.
///
/// Wellness guidance, not medical advice. Thresholds follow the FIGO
/// "normal menstruation" ranges (cycles every 24 to 38 days, cycle-to-cycle
/// variation under 8 days, bleeding up to 8 days) and the STRAW+10 signs of
/// the menopause transition (a 7+ day change in cycle length, or a 60+ day
/// gap). The notes are gentle nudges to see a doctor, never a diagnosis.

/// Bleeding days at most this many days apart belong to the same period.
const _maxGapInsidePeriod = 2;

/// Cycles used for the forecast, newest first.
const maxCyclesUsed = 6;

/// Pain from here up (out of 10) counts as severe.
const severePainFrom = 7;

/// Period pain often starts a day or two before the bleeding does.
const painLeadDays = 2;

/// The worst pain logged for [p], including the days just before it.
int worstPain(Period p, Map<DateTime, DayLog> byDate) {
  var worst = 0;
  for (var d = addDays(p.start, -painLeadDays);
      !d.isAfter(p.end);
      d = addDays(d, 1)) {
    worst = math.max(worst, byDate[d]?.pain ?? 0);
  }
  return worst;
}

/// Groups days with real bleeding (light or more) into periods, oldest first.
List<Period> periodsFromLogs(Iterable<DayLog> logs) {
  final days = logs.where((l) => l.flow.isBleeding).map((l) => l.date).toList()
    ..sort();
  final periods = <Period>[];
  DateTime? start;
  DateTime? end;
  for (final d in days) {
    if (start == null) {
      start = d;
      end = d;
    } else if (daysBetween(end!, d) <= _maxGapInsidePeriod + 1) {
      end = d;
    } else {
      periods.add(Period(start, end));
      start = d;
      end = d;
    }
  }
  if (start != null) periods.add(Period(start, end!));
  return periods;
}

enum Confidence { low, medium, high }

extension ConfidenceInfo on Confidence {
  String get label => switch (this) {
        Confidence.low => 'Rough guess',
        Confidence.medium => 'Fairly confident',
        Confidence.high => 'Confident',
      };
}

enum NoteKind {
  hardDay,
  postMenopausalBleeding,
  noPeriod90,
  irregular,
  frequent,
  longGaps,
  longPeriod,
  heavyFlow,
  severePain,
  painBetween,
  spotting,
  bleedingBetween,
}

class HealthNote {
  const HealthNote(this.kind, this.title, this.body, {this.urgent = false});
  final NoteKind kind;
  final String title;
  final String body;

  /// True when she should book a doctor soon rather than "at some point".
  final bool urgent;
}

class ForecastSettings {
  const ForecastSettings({
    this.lifeStage = LifeStage.notSure,
    this.typicalCycleLength = 28,
  });
  final LifeStage lifeStage;

  /// What she told us in onboarding, used until two periods are logged.
  final int typicalCycleLength;
}

class Forecast {
  const Forecast({
    required this.hasData,
    required this.lastStart,
    required this.cyclesUsed,
    required this.averageCycle,
    required this.spread,
    required this.nextStart,
    required this.earliest,
    required this.latest,
    required this.periodLength,
    required this.ovulation,
    required this.fertileStart,
    required this.fertileEnd,
    required this.confidence,
    required this.irregular,
    required this.notes,
    required this.daysLate,
    required this.cycleDay,
    required this.onPeriod,
    required this.cycleLengths,
  });

  /// False until at least one period is logged.
  final bool hasData;
  final DateTime? lastStart;

  /// How many logged cycles the average is built from.
  final int cyclesUsed;
  final double averageCycle;

  /// The forecast is "nextStart plus or minus spread days".
  final int spread;
  final DateTime? nextStart;
  final DateTime? earliest;
  final DateTime? latest;
  final int periodLength;
  final DateTime? ovulation;
  final DateTime? fertileStart;
  final DateTime? fertileEnd;
  final Confidence confidence;
  final bool irregular;
  final List<HealthNote> notes;

  /// Days past the latest expected start, or 0.
  final int daysLate;

  /// 1-based day of the current cycle, or null without data.
  final int? cycleDay;
  final bool onPeriod;

  /// Recent cycle lengths, oldest first (for the history chart).
  final List<int> cycleLengths;

  int get roundedCycle => averageCycle.round();

  /// Predicted bleeding days for the next [cycles] cycles (calendar shading).
  Set<DateTime> predictedPeriodDays({int cycles = 3}) {
    final next = nextStart;
    if (next == null) return const {};
    final out = <DateTime>{};
    for (var c = 0; c < cycles; c++) {
      final start = addDays(next, c * roundedCycle);
      for (var i = 0; i < periodLength; i++) {
        out.add(addDays(start, i));
      }
    }
    return out;
  }

  /// Predicted fertile days for the next [cycles] cycles.
  Set<DateTime> predictedFertileDays({int cycles = 3}) {
    final fs = fertileStart;
    final fe = fertileEnd;
    if (fs == null || fe == null) return const {};
    final out = <DateTime>{};
    for (var c = 0; c < cycles; c++) {
      final from = addDays(fs, c * roundedCycle);
      final len = daysBetween(fs, fe);
      for (var i = 0; i <= len; i++) {
        out.add(addDays(from, i));
      }
    }
    return out;
  }
}

class CycleForecaster {
  static Forecast forecast(
    Iterable<DayLog> allLogs, {
    ForecastSettings settings = const ForecastSettings(),
    DateTime? today,
  }) {
    final now = dateOnly(today ?? DateTime.now());
    final logs = allLogs.where((l) => !l.date.isAfter(now)).toList();
    final periods = periodsFromLogs(logs);
    final stage = settings.lifeStage;

    // Cycle lengths between consecutive starts, oldest first.
    final allLengths = <int>[
      for (var i = 1; i < periods.length; i++)
        daysBetween(periods[i - 1].start, periods[i].start),
    ];
    final recent = allLengths.length > maxCyclesUsed
        ? allLengths.sublist(allLengths.length - maxCyclesUsed)
        : allLengths;

    // A gap more than 1.8x the usual one is most likely a skipped or
    // unlogged period. It still counts for the "irregular" notes, but it
    // does not drag the forecast out.
    var usable = recent;
    if (recent.length >= 3) {
      final med = _median(recent);
      usable = [
        for (final l in recent)
          if (l <= med * 1.8) l
      ];
    }

    double average;
    double sd;
    if (usable.isEmpty) {
      average = settings.typicalCycleLength.clamp(21, 45).toDouble();
      sd = 0;
    } else {
      // Linear weights: the newest cycle counts most.
      var wSum = 0.0, sum = 0.0;
      for (var i = 0; i < usable.length; i++) {
        final w = (i + 1).toDouble();
        wSum += w;
        sum += w * usable[i];
      }
      average = sum / wSum;
      var varSum = 0.0;
      for (var i = 0; i < usable.length; i++) {
        final w = (i + 1).toDouble();
        varSum += w * math.pow(usable[i] - average, 2);
      }
      sd = math.sqrt(varSum / wSum);
    }

    final n = usable.length;
    final confidence = n >= 3 && sd <= 2
        ? Confidence.high
        : (n >= 2 && sd <= 4.5 ? Confidence.medium : Confidence.low);

    var spread = (sd * 1.5).round();
    final minSpread = switch (n) { 0 => 5, 1 => 4, 2 => 3, _ => 1 };
    spread = math.max(spread, minSpread);
    if (stage == LifeStage.perimenopause) spread = math.max(spread, 5);
    spread = math.min(spread, 14);

    final variation = recent.length >= 3
        ? recent.reduce(math.max) - recent.reduce(math.min)
        : 0;
    final irregular = variation >= 8 || sd > 4.5;

    // Typical bleeding length from finished periods.
    final finished =
        periods.where((p) => daysBetween(p.end, now) >= 2).toList();
    final lastFew = finished.length > maxCyclesUsed
        ? finished.sublist(finished.length - maxCyclesUsed)
        : finished;
    final periodLength = lastFew.isEmpty
        ? 5
        : (lastFew.map((p) => p.length).reduce((a, b) => a + b) /
                lastFew.length)
            .round()
            .clamp(2, 10);

    final notes = _notes(logs, periods, recent, variation, now, stage);

    if (periods.isEmpty) {
      return Forecast(
        hasData: false,
        lastStart: null,
        cyclesUsed: 0,
        averageCycle: average,
        spread: spread,
        nextStart: null,
        earliest: null,
        latest: null,
        periodLength: periodLength,
        ovulation: null,
        fertileStart: null,
        fertileEnd: null,
        confidence: Confidence.low,
        irregular: false,
        notes: notes,
        daysLate: 0,
        cycleDay: null,
        onPeriod: false,
        cycleLengths: const [],
      );
    }

    final last = periods.last;
    final lastStart = last.start;
    final rounded = average.round();
    final nextStart = addDays(lastStart, rounded);
    final earliest = addDays(nextStart, -spread);
    final latest = addDays(nextStart, spread);
    // Still bleeding (or stopped yesterday), however long it has lasted.
    final onPeriod = daysBetween(last.end, now) <= 1;
    final daysLate = onPeriod ? 0 : math.max(0, daysBetween(latest, now));

    // Ovulation is about 14 days before the next period (luteal phase 12-16).
    final ovulation = addDays(nextStart, -14);
    var fertileStart = addDays(earliest, -14 - 5);
    final fertileEnd = addDays(latest, -14 + 1);
    // Never before this period has ended.
    final afterBleed = addDays(last.end, 1);
    if (fertileStart.isBefore(afterBleed)) fertileStart = afterBleed;
    final hasFertile =
        !fertileEnd.isBefore(fertileStart) && stage != LifeStage.menopause;

    return Forecast(
      hasData: true,
      lastStart: lastStart,
      cyclesUsed: n,
      averageCycle: average,
      spread: spread,
      nextStart: nextStart,
      earliest: earliest,
      latest: latest,
      periodLength: periodLength,
      ovulation: hasFertile ? ovulation : null,
      fertileStart: hasFertile ? fertileStart : null,
      fertileEnd: hasFertile ? fertileEnd : null,
      confidence: confidence,
      irregular: irregular,
      notes: notes,
      daysLate: daysLate,
      cycleDay: daysBetween(lastStart, now) + 1,
      onPeriod: onPeriod,
      cycleLengths: recent,
    );
  }

  static List<HealthNote> _notes(
    List<DayLog> logs,
    List<Period> periods,
    List<int> recent,
    int variation,
    DateTime now,
    LifeStage stage,
  ) {
    final notes = <HealthNote>[];
    const doctor = 'It is worth mentioning to a doctor or nurse.';
    final byDate = {for (final l in logs) l.date: l};

    // Answer a very hard day straight away, even the first one ever logged.
    final todayLog = byDate[now];
    final painToday = todayLog?.pain ?? 0;
    final floodingToday = todayLog?.flow == FlowLevel.veryHeavy;
    if (painToday >= severePainFrom || floodingToday) {
      notes.add(HealthNote(
        NoteKind.hardDay,
        painToday >= severePainFrom
            ? 'Pain of $painToday/10 is a lot'
            : 'That is a very heavy day',
        'I\'m sorry today is this hard. Rest, warmth and your usual pain '
        'relief are all fair game. Please get medical help today if you '
        'soak a pad or tampon every hour, feel faint or pass out, have a '
        'fever, can\'t keep fluids down, might be pregnant, or the pain is '
        'sudden or much worse than your usual.',
        urgent: true,
      ));
    }

    // Bleeding after a year without periods always needs a check.
    final gapBeforeLast = periods.length >= 2
        ? daysBetween(periods[periods.length - 2].end, periods.last.start)
        : 0;
    final lastBleed = periods.isEmpty ? null : periods.last.end;
    final recentBleed = lastBleed != null && daysBetween(lastBleed, now) <= 60;
    if (recentBleed && (gapBeforeLast >= 365 || stage == LifeStage.menopause)) {
      notes.add(const HealthNote(
        NoteKind.postMenopausalBleeding,
        'Bleeding after menopause',
        'Any bleeding once periods have stopped for a year should be checked '
            'by a doctor soon. Most of the time the cause is not serious, '
            'but it is always worth a visit.',
        urgent: true,
      ));
    }

    if (periods.isNotEmpty && stage != LifeStage.menopause) {
      final since = daysBetween(periods.last.start, now);
      if (since >= 90 && since < 365) {
        notes.add(HealthNote(
          NoteKind.noPeriod90,
          'No period for ${since ~/ 30} months',
          stage == LifeStage.perimenopause
              ? 'Long gaps are common in perimenopause, but three months '
                  'without a period is still a good reason for a check-in. $doctor'
              : 'Three months without a period can come from stress, weight '
                  'changes, thyroid, medicines or the start of perimenopause. $doctor',
        ));
      }
    }

    if (recent.length >= 3 && variation >= 8) {
      notes.add(HealthNote(
        NoteKind.irregular,
        'Your cycle looks irregular',
        'Your recent cycles differ by up to $variation days. '
            '${stage == LifeStage.perimenopause || stage == LifeStage.notSure ? 'In your 40s this is often one of the first signs of perimenopause. ' : ''}'
            'Forecasts will be rougher for now. $doctor',
      ));
    }

    final short = recent.where((l) => l < 24).length;
    if (short >= 2) {
      notes.add(const HealthNote(
        NoteKind.frequent,
        'Periods coming close together',
        'Two or more recent cycles were shorter than 24 days. $doctor',
      ));
    }

    final long = recent.where((l) => l > 38).length;
    if (long >= 2) {
      notes.add(HealthNote(
        NoteKind.longGaps,
        'Long gaps between periods',
        'Two or more recent cycles were longer than 38 days. '
            '${recent.any((l) => l >= 60) ? 'A gap of 60+ days is a common sign of later perimenopause. ' : ''}'
            '$doctor',
      ));
    }

    final lastThree =
        periods.length > 3 ? periods.sublist(periods.length - 3) : periods;
    if (lastThree.any((p) => p.length > 8)) {
      final current = lastThree.last;
      final stillGoing =
          current.length > 8 && daysBetween(current.end, now) <= 1;
      notes.add(HealthNote(
        NoteKind.longPeriod,
        stillGoing ? 'Day ${current.length} of bleeding' : 'A long period',
        stillGoing
            ? 'Periods usually stop within 8 days. Please book a doctor soon, '
                'and sooner if you feel dizzy, weak or short of breath.'
            : 'Bleeding for more than 8 days is worth checking, especially if '
                'it keeps happening or you feel tired or dizzy. $doctor',
        urgent: stillGoing,
      ));
    }

    int daysWithFlow(Period p, FlowLevel atLeast) {
      var count = 0;
      for (var d = p.start; !d.isAfter(p.end); d = addDays(d, 1)) {
        if ((byDate[d]?.flow.index ?? 0) >= atLeast.index) count++;
      }
      return count;
    }

    final veryHeavy =
        lastThree.any((p) => daysWithFlow(p, FlowLevel.veryHeavy) >= 2);
    if (veryHeavy ||
        lastThree.any((p) => daysWithFlow(p, FlowLevel.heavy) >= 3)) {
      notes.add(HealthNote(
        NoteKind.heavyFlow,
        veryHeavy ? 'Very heavy flow' : 'Several heavy days',
        'Soaking through protection every hour or two, passing large clots, '
        'or feeling faint can mean heavy menstrual bleeding, which is very '
        'treatable and can lower your iron. $doctor',
      ));
    }

    if (lastThree.where((p) => worstPain(p, byDate) >= severePainFrom).length >=
        2) {
      notes.add(const HealthNote(
        NoteKind.severePain,
        'Strong period pain',
        'Pain of 7/10 or more in two recent periods is not something you '
            'just have to put up with. Conditions like endometriosis, adenomyosis '
            'or fibroids can be helped. $doctor',
      ));
    }

    // Strong pain away from any period in the last 3 months. The last two days
    // are left out: they may be the run-up to a period that hasn't started.
    final painfulDays = logs
        .where((l) =>
            (l.pain ?? 0) >= severePainFrom &&
            daysBetween(l.date, now) <= 90 &&
            daysBetween(l.date, now) > painLeadDays &&
            !periods.any((p) =>
                !l.date.isBefore(addDays(p.start, -painLeadDays)) &&
                !l.date.isAfter(addDays(p.end, 1))))
        .length;
    if (painfulDays >= 2) {
      notes.add(const HealthNote(
        NoteKind.painBetween,
        'Strong pain outside your period',
        'You logged pain of 7/10 or more on days away from your period. '
            'Pelvic or belly pain between periods has many causes, and most '
            'can be treated. $doctor',
      ));
    }

    // Spotting away from any period in the last 3 months.
    bool nearPeriod(DateTime d) => periods.any((p) =>
        !d.isBefore(addDays(p.start, -3)) && !d.isAfter(addDays(p.end, 3)));
    final spots = logs
        .where((l) =>
            l.flow == FlowLevel.spotting &&
            daysBetween(l.date, now) <= 90 &&
            !nearPeriod(l.date))
        .length;
    if (spots >= 2) {
      notes.add(const HealthNote(
        NoteKind.spotting,
        'Spotting between periods',
        'Some spotting between periods can be harmless, but if it keeps '
            'happening or follows sex it should be checked. $doctor',
      ));
    }

    // A short, light bleed that comes well before the next period is due
    // (rather than a real new cycle) in the last 3 months.
    final between = <Period>[
      for (var i = 1; i < periods.length; i++)
        if (daysBetween(periods[i].start, now) <= 90 &&
            periods[i].length <= 3 &&
            daysBetween(periods[i - 1].start, periods[i].start) < 18 &&
            !_hasFlowAbove(byDate, periods[i], FlowLevel.light))
          periods[i],
    ];
    if (between.isNotEmpty) {
      notes.add(const HealthNote(
        NoteKind.bleedingBetween,
        'Bleeding between periods',
        'You logged a short, light bleed in the middle of a cycle. It can '
            'be harmless (hormone shifts, a new pill, an IUD), but bleeding '
            'between periods should be checked, especially if it happens '
            'again or after sex. $doctor',
      ));
    }

    return notes;
  }

  static bool _hasFlowAbove(
      Map<DateTime, DayLog> byDate, Period p, FlowLevel level) {
    for (var d = p.start; !d.isAfter(p.end); d = addDays(d, 1)) {
      if ((byDate[d]?.flow.index ?? 0) > level.index) return true;
    }
    return false;
  }

  static double _median(List<int> values) {
    final s = [...values]..sort();
    final mid = s.length ~/ 2;
    return s.length.isOdd ? s[mid].toDouble() : (s[mid - 1] + s[mid]) / 2;
  }
}
