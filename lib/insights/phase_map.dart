import '../cycle/cycle_models.dart';
import '../models/cycle.dart' show CycleStatus, Phase;

/// Where one past day fell in her cycle, worked out from her own logged
/// periods (not from an average), so patterns line up with real cycles.
class DayPhase {
  const DayPhase({
    required this.phase,
    required this.cycleIndex,
    required this.cycleDay,
    this.daysBeforeNext,
  });

  final Phase phase;

  /// Which logged period this day belongs to (0 = oldest).
  final int cycleIndex;

  /// 1-based day of that cycle.
  final int cycleDay;

  /// Days until the next period starts (1 = the day before), when known.
  final int? daysBeforeNext;
}

extension PhaseInfo on Phase {
  String get label => switch (this) {
        Phase.menstrual => 'Period days',
        Phase.follicular => 'After your period',
        Phase.ovulation => 'Mid-cycle',
        Phase.luteal => 'Second half',
        Phase.lateLuteal => 'Pre-period days',
      };

  String get emoji => switch (this) {
        Phase.menstrual => '🌑',
        Phase.follicular => '🌒',
        Phase.ovulation => '🌕',
        Phase.luteal => '🌖',
        Phase.lateLuteal => '🌘',
      };
}

/// Cycles longer than this are probably a skipped or unlogged period, so
/// only the bleeding days of them are given a phase.
const _maxMappableCycle = 45;

/// The phase of [day], or null when it cannot be known honestly (before
/// the first logged period, or past the bleeding of the latest one).
DayPhase? phaseOn(DateTime day, List<Period> periods) {
  final d = dateOnly(day);
  var idx = -1;
  for (var i = 0; i < periods.length; i++) {
    if (!periods[i].start.isAfter(d)) idx = i;
  }
  if (idx < 0) return null;
  final p = periods[idx];
  final cycleDay = daysBetween(p.start, d) + 1;
  final next = idx + 1 < periods.length ? periods[idx + 1].start : null;
  final length = next == null ? null : daysBetween(p.start, next);
  final daysBefore = next == null ? null : daysBetween(d, next);

  if (!d.isAfter(p.end)) {
    return DayPhase(
        phase: Phase.menstrual,
        cycleIndex: idx,
        cycleDay: cycleDay,
        daysBeforeNext: daysBefore);
  }
  if (length == null || length > _maxMappableCycle) return null;

  var phase = CycleStatus.phaseFor(cycleDay, length);
  // Bleeding already stopped, so it is not a period day any more.
  if (phase == Phase.menstrual) phase = Phase.follicular;
  return DayPhase(
      phase: phase,
      cycleIndex: idx,
      cycleDay: cycleDay,
      daysBeforeNext: daysBefore);
}

/// Today's phase from the forecast, for self-care suggestions.
Phase? currentPhase(
    {required int? cycleDay,
    required int cycleLength,
    required bool onPeriod}) {
  if (onPeriod) return Phase.menstrual;
  if (cycleDay == null) return null;
  final length = cycleLength.clamp(21, 45);
  if (cycleDay > length) return Phase.lateLuteal; // late, still waiting
  final phase = CycleStatus.phaseFor(cycleDay, length);
  return phase == Phase.menstrual ? Phase.follicular : phase;
}
