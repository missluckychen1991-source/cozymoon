import '../cycle/cycle_models.dart';
import '../models/cycle.dart' show Phase;
import 'phase_map.dart';

/// Links what she logs to where she was in her cycle, so she can see things
/// like "low mood tends to show up about 3 days before your period".
///
/// These are patterns in her own notes, not a diagnosis. Nothing leaves the
/// phone: all of this is worked out on the device.

/// Something she can log that we look for patterns in.
class TrackedThing {
  const TrackedThing(this.id, this.label, this.emoji, this.tends, this.test);
  final String id;
  final String label;
  final String emoji;

  /// The start of a sentence with the verb agreeing, e.g. "Cramps tend".
  final String tends;
  final bool Function(DayLog log) test;
}

String _moodTends(Mood m) => switch (m) {
      Mood.calm => 'Calm days tend',
      Mood.happy => 'Happy days tend',
      Mood.energetic => 'Extra energy tends',
      Mood.low => 'Low mood tends',
      Mood.irritable => 'Irritability tends',
      Mood.anxious => 'Anxiety tends',
      Mood.teary => 'Teary moments tend',
    };

String _symptomTends(Symptom s) => switch (s) {
      Symptom.cramps => 'Cramps tend',
      Symptom.headache => 'Headaches tend',
      Symptom.bloating => 'Bloating tends',
      Symptom.tenderBreasts => 'Tender breasts tend',
      Symptom.backache => 'Backache tends',
      Symptom.acne => 'Breakouts tend',
      Symptom.tired => 'Tiredness tends',
      Symptom.cravings => 'Cravings tend',
      Symptom.nausea => 'Nausea tends',
      Symptom.hotFlash => 'Hot flashes tend',
      Symptom.nightSweats => 'Night sweats tend',
      Symptom.poorSleep => 'Poor sleep tends',
      Symptom.brainFog => 'Brain fog tends',
      Symptom.jointAches => 'Achy joints tend',
      Symptom.dryness => 'Dryness tends',
      Symptom.palpitations => 'A racing heart tends',
    };

String _moodLabel(Mood m) => switch (m) {
      Mood.calm => 'Feeling calm',
      Mood.happy => 'Feeling happy',
      Mood.energetic => 'Extra energy',
      Mood.low => 'Low mood',
      Mood.irritable => 'Feeling irritable',
      Mood.anxious => 'Feeling anxious',
      Mood.teary => 'Teary moments',
    };

const _symptomEmoji = <Symptom, String>{
  Symptom.cramps: '🌀',
  Symptom.headache: '🤕',
  Symptom.bloating: '🎈',
  Symptom.tenderBreasts: '💗',
  Symptom.backache: '🪑',
  Symptom.acne: '🫧',
  Symptom.tired: '😴',
  Symptom.cravings: '🍫',
  Symptom.nausea: '🤢',
  Symptom.hotFlash: '🔥',
  Symptom.nightSweats: '💦',
  Symptom.poorSleep: '🌙',
  Symptom.brainFog: '🌫️',
  Symptom.jointAches: '🦴',
  Symptom.dryness: '🏜️',
  Symptom.palpitations: '💓',
};

String symptomEmoji(Symptom s) => _symptomEmoji[s] ?? '•';

final List<TrackedThing> trackedThings = [
  for (final s in Symptom.values)
    TrackedThing('symptom.${s.name}', s.label, symptomEmoji(s),
        _symptomTends(s), (l) => l.symptoms.contains(s)),
  for (final m in Mood.values)
    TrackedThing('mood.${m.name}', _moodLabel(m), m.emoji, _moodTends(m),
        (l) => l.moods.contains(m)),
  TrackedThing('pain.strong', 'Pain of 5/10 or more', '⚡',
      'Strong pain (5/10 or more) tends', (l) => (l.pain ?? 0) >= 5),
];

class PatternInsight {
  const PatternInsight({
    required this.thing,
    required this.phase,
    required this.occurrences,
    required this.inPhase,
    required this.cycles,
    this.typicalDaysBefore,
    this.typicalCycleDay,
  });

  final TrackedThing thing;
  final Phase phase;

  /// Days she logged it (where the phase is known).
  final int occurrences;

  /// Of those, how many fell in [phase].
  final int inPhase;

  /// How many different cycles it showed up in during [phase].
  final int cycles;

  /// Median days before the next period, for second-half patterns.
  final int? typicalDaysBefore;

  /// Median cycle day, for period and first-half patterns.
  final int? typicalCycleDay;

  double get share => inPhase / occurrences;

  /// A friendly one-liner, e.g. "Low mood tends to show up about 3 days
  /// before your period."
  String get message {
    final what = thing.tends;
    switch (phase) {
      case Phase.luteal:
      case Phase.lateLuteal:
        final n = typicalDaysBefore ?? 3;
        return n <= 1
            ? '$what to show up the day before your period.'
            : '$what to show up about $n days before your period.';
      case Phase.menstrual:
        final n = typicalCycleDay ?? 1;
        return n <= 1
            ? '$what to show up on the first day of your period.'
            : '$what to show up around day $n of your period.';
      case Phase.follicular:
        return '$what to show up in the week or so after your period '
            '(around cycle day ${typicalCycleDay ?? 8}).';
      case Phase.ovulation:
        return '$what to show up mid-cycle '
            '(around cycle day ${typicalCycleDay ?? 14}).';
    }
  }

  /// "Seen on 5 of 6 days, across 3 cycles."
  String get evidence => 'Seen on $inPhase of the $occurrences days you logged '
      'it, across $cycles cycles.';

  /// When to expect it next, given the next predicted period start.
  DateTime? nextExpected(DateTime? nextStart, DateTime? lastStart) {
    if ((phase == Phase.luteal || phase == Phase.lateLuteal) &&
        nextStart != null) {
      return addDays(nextStart, -(typicalDaysBefore ?? 3));
    }
    if (lastStart != null && typicalCycleDay != null) {
      final base =
          phase == Phase.menstrual && nextStart != null ? nextStart : lastStart;
      return addDays(base, typicalCycleDay! - 1);
    }
    return null;
  }
}

int _median(List<int> values) {
  final s = [...values]..sort();
  return s[s.length ~/ 2];
}

/// Finds things that keep showing up in the same part of her cycle.
///
/// A pattern needs at least [minDays] logged days, in at least [minCycles]
/// different cycles, with at least [minShare] of them in the same phase.
/// Only the last 12 months are used, so old patterns fade out.
List<PatternInsight> findPatterns(
  Iterable<DayLog> logs,
  List<Period> periods, {
  required DateTime today,
  int minDays = 3,
  int minCycles = 2,
  double minShare = 0.6,
  int max = 6,
}) {
  final since = addDays(today, -365);
  final recent = logs
      .where((l) => !l.date.isBefore(since) && !l.date.isAfter(today))
      .toList();
  final phases = <DateTime, DayPhase?>{
    for (final l in recent) l.date: phaseOn(l.date, periods)
  };

  final out = <PatternInsight>[];
  for (final thing in trackedThings) {
    final hits = <DayPhase>[
      for (final l in recent)
        if (thing.test(l) && phases[l.date] != null) phases[l.date]!,
    ];
    if (hits.length < minDays) continue;

    // Late luteal and luteal are both "before your period"; count them
    // together so a symptom spread across both still shows up.
    Phase bucket(Phase p) => p == Phase.lateLuteal ? Phase.luteal : p;
    final byPhase = <Phase, List<DayPhase>>{};
    for (final h in hits) {
      byPhase.putIfAbsent(bucket(h.phase), () => []).add(h);
    }
    final best = byPhase.entries
        .reduce((a, b) => b.value.length > a.value.length ? b : a);
    final inPhase = best.value;
    final cycles = inPhase.map((h) => h.cycleIndex).toSet().length;
    if (inPhase.length < minDays || cycles < minCycles) continue;
    if (inPhase.length / hits.length < minShare) continue;

    var phase = best.key;
    int? daysBefore;
    int? cycleDay;
    if (phase == Phase.luteal) {
      final before = [
        for (final h in inPhase)
          if (h.daysBeforeNext != null) h.daysBeforeNext!
      ];
      if (before.isEmpty) continue;
      daysBefore = _median(before);
      if (daysBefore <= 5) phase = Phase.lateLuteal;
    } else {
      cycleDay = _median([for (final h in inPhase) h.cycleDay]);
    }

    out.add(PatternInsight(
      thing: thing,
      phase: phase,
      occurrences: hits.length,
      inPhase: inPhase.length,
      cycles: cycles,
      typicalDaysBefore: daysBefore,
      typicalCycleDay: cycleDay,
    ));
  }

  out.sort((a, b) {
    final byCycles = b.cycles.compareTo(a.cycles);
    if (byCycles != 0) return byCycles;
    return (b.share * b.inPhase).compareTo(a.share * a.inPhase);
  });
  return out.take(max).toList();
}

/// One calendar month of her logs, for the trend chart.
class MonthSummary {
  const MonthSummary({
    required this.month,
    required this.loggedDays,
    required this.bleedingDays,
    required this.symptomDays,
    required this.lowMoodDays,
    required this.hotFlashDays,
    required this.poorSleepDays,
    required this.averagePain,
    required this.topSymptoms,
  });

  /// The first day of the month.
  final DateTime month;
  final int loggedDays;
  final int bleedingDays;

  /// Days with at least one symptom.
  final int symptomDays;

  /// Days with a low, irritable, anxious or teary mood.
  final int lowMoodDays;

  /// Days with hot flashes or night sweats.
  final int hotFlashDays;
  final int poorSleepDays;

  /// Average of the pain scores she logged, or null.
  final double? averagePain;

  /// Most-logged symptoms this month, most first (up to 3).
  final List<Symptom> topSymptoms;
}

const lowMoods = {Mood.low, Mood.irritable, Mood.anxious, Mood.teary};

/// The last [months] calendar months, oldest first, including this one.
List<MonthSummary> monthlyTrend(Iterable<DayLog> logs,
    {required DateTime today, int months = 6}) {
  final out = <MonthSummary>[];
  for (var i = months - 1; i >= 0; i--) {
    final start = DateTime(today.year, today.month - i);
    final end = DateTime(start.year, start.month + 1);
    final inMonth = logs
        .where((l) => !l.date.isBefore(start) && l.date.isBefore(end))
        .toList();
    final counts = <Symptom, int>{};
    for (final l in inMonth) {
      for (final s in l.symptoms) {
        counts[s] = (counts[s] ?? 0) + 1;
      }
    }
    final top = counts.entries.toList()
      ..sort((a, b) => b.value != a.value
          ? b.value.compareTo(a.value)
          : a.key.index.compareTo(b.key.index));
    final pains = [
      for (final l in inMonth)
        if (l.pain != null) l.pain!
    ];
    out.add(MonthSummary(
      month: start,
      loggedDays: inMonth.length,
      bleedingDays: inMonth.where((l) => l.flow.isBleeding).length,
      symptomDays: inMonth.where((l) => l.symptoms.isNotEmpty).length,
      lowMoodDays: inMonth.where((l) => l.moods.any(lowMoods.contains)).length,
      hotFlashDays: inMonth
          .where((l) =>
              l.symptoms.contains(Symptom.hotFlash) ||
              l.symptoms.contains(Symptom.nightSweats))
          .length,
      poorSleepDays:
          inMonth.where((l) => l.symptoms.contains(Symptom.poorSleep)).length,
      averagePain:
          pains.isEmpty ? null : pains.reduce((a, b) => a + b) / pains.length,
      topSymptoms: [for (final e in top.take(3)) e.key],
    ));
  }
  return out;
}
