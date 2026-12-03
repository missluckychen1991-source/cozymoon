/// Gentle streaks: they celebrate showing up and never count what's missing.
///
/// - Rest days are built in, so skipping a day or two keeps the glow going.
/// - Badges come from total pages written, so nothing can ever be taken away.
/// - Every message is encouraging; none talk about loss or breaking.
library;

import '../cycle/cycle_models.dart' show addDays, dateOnly, daysBetween;

class CozyStreak {
  const CozyStreak({
    required this.current,
    required this.thisWeek,
    required this.total,
    required this.todayDone,
    required this.week,
  });

  /// Pages written in the current gentle run (gaps up to the rest days are OK).
  final int current;

  /// Pages written in the last 7 days, today included.
  final int thisWeek;
  final int total;
  final bool todayDone;

  /// The last 7 days, oldest first: true where she wrote.
  final List<bool> week;

  static const empty = CozyStreak(
      current: 0,
      thisWeek: 0,
      total: 0,
      todayDone: false,
      week: [false, false, false, false, false, false, false]);
}

CozyStreak computeStreak(Iterable<DateTime> days, DateTime today,
    {int restDays = 2}) {
  final t = dateOnly(today);
  final set = {
    for (final d in days)
      if (!dateOnly(d).isAfter(t)) dateOnly(d)
  };
  if (set.isEmpty) return CozyStreak.empty;
  final sorted = set.toList()..sort((a, b) => b.compareTo(a));

  var current = 0;
  // The run is still glowing if the latest page is within the rest window.
  if (daysBetween(sorted.first, t) <= restDays + 1) {
    current = 1;
    for (var i = 1; i < sorted.length; i++) {
      if (daysBetween(sorted[i], sorted[i - 1]) > restDays + 1) break;
      current++;
    }
  }
  final week = [for (var i = 6; i >= 0; i--) set.contains(addDays(t, -i))];
  return CozyStreak(
    current: current,
    thisWeek: week.where((d) => d).length,
    total: set.length,
    todayDone: set.contains(t),
    week: week,
  );
}

class GardenBadge {
  const GardenBadge(this.pages, this.emoji, this.name);
  final int pages;
  final String emoji;
  final String name;
}

/// Earned by total pages, kept forever.
const gardenBadges = [
  GardenBadge(1, '🌰', 'First seed'),
  GardenBadge(3, '🌱', 'Seedling'),
  GardenBadge(7, '🌿', 'Sprout'),
  GardenBadge(14, '🌼', 'First bloom'),
  GardenBadge(30, '🌳', 'Little tree'),
  GardenBadge(60, '🏡', 'Cozy garden'),
  GardenBadge(100, '🌙', 'Moon garden'),
];

List<GardenBadge> earnedBadges(int total) => [
      for (final b in gardenBadges)
        if (total >= b.pages) b
    ];

GardenBadge? nextBadge(int total) =>
    gardenBadges.where((b) => b.pages > total).firstOrNull;

/// A soft line for the journal card. Never mentions anything missed.
String gentleNote(CozyStreak s) {
  if (s.total == 0) {
    return 'Your journal is here whenever you want it. No pressure, ever.';
  }
  if (s.todayDone) {
    if (s.current >= 3) {
      return '${s.current} cozy check-ins lately. Look at you, showing up '
          'for yourself. 🌙';
    }
    return 'Thanks for checking in with yourself today. That counts.';
  }
  if (s.current > 0) {
    return 'Your candle is still glowing. Pop in today if you feel like it.';
  }
  return 'Welcome back. Every page is a fresh one, and you\'ve already '
      'written ${s.total}. 🌷';
}

/// The note shown right after she saves a page.
String savedNote(CozyStreak s) {
  final badge = gardenBadges.where((b) => b.pages == s.total).firstOrNull;
  if (badge != null && s.total > 1) {
    return '${badge.emoji} ${badge.name}! ${s.total} pages in your garden.';
  }
  return 'Saved. Thank you for being gentle with yourself. 🌙';
}
