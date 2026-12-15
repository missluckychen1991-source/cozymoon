import 'dart:math' as math;

import '../cycle/cycle_models.dart';
import 'patterns.dart' show lowMoods;

/// Perimenopause mode: a gentle look at how her cycle and body are shifting.
///
/// The signs follow the STRAW+10 staging used by menopause specialists:
/// cycle lengths that keep changing by 7+ days are a common early sign, and
/// gaps of 60+ days are common later on. This is information, not a
/// diagnosis: only a clinician can say what stage someone is in.

enum TransitionSign { none, earlyChanges, laterChanges }

extension TransitionSignInfo on TransitionSign {
  String get headline => switch (this) {
        TransitionSign.none => 'No big cycle shifts so far',
        TransitionSign.earlyChanges => 'Your cycle length is wandering',
        TransitionSign.laterChanges => 'Some long gaps between periods',
      };

  String get body => switch (this) {
        TransitionSign.none =>
          'Your logged cycles look fairly steady. Keep logging and I\'ll '
              'tell you if anything starts to shift.',
        TransitionSign.earlyChanges =>
          'Cycles that change length by a week or more, again and again, '
              'are one of the most common early signs of perimenopause.',
        TransitionSign.laterChanges =>
          'Gaps of 60 days or more are common in the later part of '
              'perimenopause, as periods start to space out.',
      };
}

enum Trend { up, down, steady, none }

/// How often something showed up in the last 30 days vs the 30 before.
class SymptomTrend {
  const SymptomTrend(this.label, this.emoji, this.recent, this.previous);
  final String label;
  final String emoji;
  final int recent;
  final int previous;

  Trend get trend {
    if (recent == 0 && previous == 0) return Trend.none;
    final diff = recent - previous;
    if (diff.abs() < 3) return Trend.steady;
    return diff > 0 ? Trend.up : Trend.down;
  }

  String get summary => switch (trend) {
        Trend.none => 'Not logged lately',
        Trend.steady => '$recent days this month, about the same as before',
        Trend.up => '$recent days this month, up from $previous',
        Trend.down => '$recent days this month, down from $previous',
      };
}

/// A "what's normal at this stage" tip.
class StageTip {
  const StageTip(this.emoji, this.title, this.body, {this.checkIf});
  final String emoji;
  final String title;
  final String body;

  /// When it is worth talking to a doctor about it.
  final String? checkIf;
}

class PerimenopauseReport {
  const PerimenopauseReport({
    required this.cycleLengths,
    required this.earlierAverage,
    required this.recentAverage,
    required this.bigSwings,
    required this.skippedPeriods,
    required this.daysSinceLastPeriod,
    required this.sign,
    required this.hotFlashes,
    required this.nightSweats,
    required this.sleep,
    required this.mood,
    required this.tips,
  });

  /// Cycle lengths that started in the last 12 months, oldest first.
  final List<int> cycleLengths;

  /// Average of the older half vs the newest 3 cycles (null if too few).
  final double? earlierAverage;
  final double? recentAverage;

  /// Times a cycle differed from the one before by 7+ days.
  final int bigSwings;

  /// Gaps of 60+ days in the last 12 months (including right now).
  final int skippedPeriods;
  final int? daysSinceLastPeriod;
  final TransitionSign sign;

  final SymptomTrend hotFlashes;
  final SymptomTrend nightSweats;
  final SymptomTrend sleep;
  final SymptomTrend mood;
  final List<StageTip> tips;

  /// Recent minus earlier average cycle length, in whole days.
  int? get drift => earlierAverage == null || recentAverage == null
      ? null
      : (recentAverage! - earlierAverage!).round();

  String get driftSummary {
    final d = drift;
    if (d == null) {
      return 'Log a few more periods and I\'ll show how your cycle length '
          'is changing.';
    }
    if (d.abs() < 3) {
      return 'Your cycles are about the same length as earlier this year '
          '(around ${recentAverage!.round()} days).';
    }
    return d > 0
        ? 'Your recent cycles are about $d days longer than earlier this '
            'year (${earlierAverage!.round()} → ${recentAverage!.round()} days).'
        : 'Your recent cycles are about ${-d} days shorter than earlier this '
            'year (${earlierAverage!.round()} → ${recentAverage!.round()} days).';
  }

  List<SymptomTrend> get trends => [hotFlashes, nightSweats, sleep, mood];

  static PerimenopauseReport from(
    Iterable<DayLog> allLogs,
    List<Period> periods, {
    required DateTime today,
  }) {
    final logs = allLogs.where((l) => !l.date.isAfter(today)).toList();
    final yearAgo = addDays(today, -365);

    final lengths = <int>[
      for (var i = 1; i < periods.length; i++)
        if (!periods[i - 1].start.isBefore(yearAgo))
          daysBetween(periods[i - 1].start, periods[i].start),
    ];

    double avg(List<int> xs) => xs.reduce((a, b) => a + b) / xs.length;
    double? earlier;
    double? recent;
    if (lengths.length >= 4) {
      final r = lengths.sublist(lengths.length - 3);
      final e = lengths.sublist(0, lengths.length - 3);
      earlier = avg(e);
      recent = avg(r);
    }

    // The last 10 cycles, as in STRAW+10's "persistent" difference.
    final last10 =
        lengths.length > 10 ? lengths.sublist(lengths.length - 10) : lengths;
    var swings = 0;
    for (var i = 1; i < last10.length; i++) {
      if ((last10[i] - last10[i - 1]).abs() >= 7) swings++;
    }

    final since =
        periods.isEmpty ? null : daysBetween(periods.last.start, today);
    final skipped =
        lengths.where((l) => l >= 60).length + ((since ?? 0) >= 60 ? 1 : 0);

    final sign = skipped > 0
        ? TransitionSign.laterChanges
        : (swings >= 2 ? TransitionSign.earlyChanges : TransitionSign.none);

    SymptomTrend trend(String label, String emoji, bool Function(DayLog) test) {
      final last30 = addDays(today, -29);
      final prev30 = addDays(today, -59);
      var r = 0, p = 0;
      for (final l in logs) {
        if (!test(l)) continue;
        if (!l.date.isBefore(last30)) {
          r++;
        } else if (!l.date.isBefore(prev30)) {
          p++;
        }
      }
      return SymptomTrend(label, emoji, r, p);
    }

    final hot = trend(
        'Hot flashes', '🔥', (l) => l.symptoms.contains(Symptom.hotFlash));
    final sweats = trend(
        'Night sweats', '💦', (l) => l.symptoms.contains(Symptom.nightSweats));
    final sleep = trend(
        'Poor sleep', '🌙', (l) => l.symptoms.contains(Symptom.poorSleep));
    final mood = trend(
        'Low or wobbly mood', '🌧️', (l) => l.moods.any(lowMoods.contains));
    final fog = logs.any((l) =>
        l.symptoms.contains(Symptom.brainFog) &&
        daysBetween(l.date, today) < 60);
    final joints = logs.any((l) =>
        l.symptoms.contains(Symptom.jointAches) &&
        daysBetween(l.date, today) < 60);

    return PerimenopauseReport(
      cycleLengths: lengths,
      earlierAverage: earlier,
      recentAverage: recent,
      bigSwings: swings,
      skippedPeriods: skipped,
      daysSinceLastPeriod: since,
      sign: sign,
      hotFlashes: hot,
      nightSweats: sweats,
      sleep: sleep,
      mood: mood,
      tips: _tips(
        sign: sign,
        skipped: skipped,
        hot: hot.recent + sweats.recent + hot.previous + sweats.previous > 0,
        sleep: sleep.recent + sleep.previous > 0,
        mood: mood.recent + mood.previous > 0,
        fog: fog,
        joints: joints,
      ),
    );
  }

  /// True when her logs show changes common in perimenopause, so the app
  /// can gently offer perimenopause mode.
  bool get worthMentioning =>
      sign != TransitionSign.none ||
      math.max(hotFlashes.recent, nightSweats.recent) >= 3;
}

List<StageTip> _tips({
  required TransitionSign sign,
  required int skipped,
  required bool hot,
  required bool sleep,
  required bool mood,
  required bool fog,
  required bool joints,
}) {
  final tips = <StageTip>[
    const StageTip(
      '🌗',
      'Changing cycles are normal here',
      'Perimenopause usually starts in your 40s and lasts around 4 to 8 '
          'years. Cycles often get shorter first, then longer and less '
          'predictable. Your forecast will be rougher, and that\'s okay.',
      checkIf: 'periods come closer than every 21 days, last more than 8 '
          'days, or are much heavier than before.',
    ),
  ];
  if (skipped > 0) {
    tips.add(const StageTip(
      '🗓️',
      'Skipped periods',
      'Missing a period, or going 2 months or more without one, is common '
          'later in perimenopause. You can still ovulate now and then, so '
          'if you are avoiding pregnancy, keep using contraception until '
          'you have gone 12 months with no period (2 years if under 50).',
      checkIf: 'you bleed again after 12 months without a period. That '
          'always deserves a check.',
    ));
  }
  if (hot) {
    tips.add(const StageTip(
      '🔥',
      'Hot flashes and night sweats',
      'About 3 in 4 people get them. Layers, a fan by the bed, cool water '
          'and easing off alcohol, caffeine or spicy food can take the edge '
          'off.',
      checkIf: 'they disturb your sleep or days. There are effective '
          'hormonal and non-hormonal treatments worth asking about.',
    ));
  }
  if (sleep) {
    tips.add(const StageTip(
      '🌙',
      'Wobbly sleep',
      'Shifting hormones and night sweats can make sleep lighter. A cool, '
          'dark room, the same wake-up time every day and a slow wind-down '
          'all help.',
      checkIf: 'poor sleep goes on for weeks or you feel exhausted most days.',
    ));
  }
  if (mood) {
    tips.add(const StageTip(
      '🌧️',
      'Mood swings are not a character flaw',
      'Hormone ups and downs can bring irritability, anxiety or teary days, '
          'even if you have never had them before.',
      checkIf: 'low mood lasts more than 2 weeks, or you have thoughts of '
          'harming yourself. Please reach out to a doctor or a crisis line.',
    ));
  }
  if (fog) {
    tips.add(const StageTip(
      '🌫️',
      'Brain fog',
      'Forgetting words or losing your train of thought is common in '
          'perimenopause and usually eases afterwards. Lists and sleep help.',
    ));
  }
  if (joints) {
    tips.add(const StageTip(
      '🦴',
      'Achy joints',
      'Falling estrogen can make joints stiffer. Gentle movement, '
          'stretching and strength work help keep them happy.',
    ));
  }
  if (sign == TransitionSign.none && skipped == 0) {
    tips.add(const StageTip(
      '💪',
      'Look after future you',
      'Strength training, calcium and vitamin D, and regular movement '
          'protect bones and heart through the menopause years.',
    ));
  }
  return tips;
}
