/// A gentle mood-and-body journal: one page per day, every field optional.
library;

import '../cycle/cycle_models.dart' show dateOnly, dayKey, parseDayKey;

/// Mood as weather, so no feeling is "bad", just passing through.
enum InnerWeather { sunny, partlyCloudy, foggy, rainy, stormy, starry }

extension InnerWeatherInfo on InnerWeather {
  String get emoji => switch (this) {
        InnerWeather.sunny => '☀️',
        InnerWeather.partlyCloudy => '⛅',
        InnerWeather.foggy => '🌫️',
        InnerWeather.rainy => '🌧️',
        InnerWeather.stormy => '⛈️',
        InnerWeather.starry => '✨',
      };

  String get label => switch (this) {
        InnerWeather.sunny => 'Bright',
        InnerWeather.partlyCloudy => 'Mixed',
        InnerWeather.foggy => 'Foggy',
        InnerWeather.rainy => 'Heavy-hearted',
        InnerWeather.stormy => 'Stormy',
        InnerWeather.starry => 'Peaceful',
      };
}

enum BodyFeel {
  rested,
  energized,
  cozy,
  tense,
  achy,
  sore,
  heavy,
  restless,
  bloated,
  wired,
}

extension BodyFeelInfo on BodyFeel {
  String get label => switch (this) {
        BodyFeel.rested => 'Rested',
        BodyFeel.energized => 'Energized',
        BodyFeel.cozy => 'Cozy',
        BodyFeel.tense => 'Tense shoulders',
        BodyFeel.achy => 'Achy',
        BodyFeel.sore => 'Sore muscles',
        BodyFeel.heavy => 'Heavy',
        BodyFeel.restless => 'Restless',
        BodyFeel.bloated => 'Bloated',
        BodyFeel.wired => 'Wired but tired',
      };
}

/// Energy from 1 (running on fumes) to 5 (full battery).
const energyEmoji = ['🪫', '🔋', '🔋🔋', '🔋🔋🔋', '⚡'];
const energyLabels = [
  'Running on fumes',
  'Low',
  'Steady',
  'Good',
  'Full battery',
];

class JournalEntry {
  JournalEntry({
    required DateTime date,
    this.weather,
    this.energy,
    this.body = const {},
    this.goodThing = '',
    this.note = '',
  }) : date = dateOnly(date);

  final DateTime date;
  final InnerWeather? weather;

  /// 1 to 5, or null when skipped.
  final int? energy;
  final Set<BodyFeel> body;

  /// "One small good thing" from today.
  final String goodThing;
  final String note;

  bool get isEmpty =>
      weather == null &&
      energy == null &&
      body.isEmpty &&
      goodThing.trim().isEmpty &&
      note.trim().isEmpty;

  JournalEntry copyWith({
    InnerWeather? weather,
    bool clearWeather = false,
    int? energy,
    bool clearEnergy = false,
    Set<BodyFeel>? body,
    String? goodThing,
    String? note,
  }) =>
      JournalEntry(
        date: date,
        weather: clearWeather ? null : (weather ?? this.weather),
        energy: clearEnergy ? null : (energy ?? this.energy),
        body: body ?? this.body,
        goodThing: goodThing ?? this.goodThing,
        note: note ?? this.note,
      );

  Map<String, Object?> toJson() => {
        'date': dayKey(date),
        if (weather != null) 'weather': weather!.name,
        if (energy != null) 'energy': energy,
        if (body.isNotEmpty) 'body': [for (final b in body) b.name],
        if (goodThing.isNotEmpty) 'goodThing': goodThing,
        if (note.isNotEmpty) 'note': note,
      };

  static JournalEntry? fromJson(Map<String, Object?> json) {
    final date = parseDayKey(json['date'] as String? ?? '');
    if (date == null) return null;
    final energy = json['energy'];
    return JournalEntry(
      date: date,
      weather: InnerWeather.values
          .where((w) => w.name == json['weather'])
          .firstOrNull,
      energy: energy is int && energy >= 1 && energy <= 5 ? energy : null,
      body: {
        for (final n in (json['body'] as List? ?? const []))
          ...BodyFeel.values.where((b) => b.name == n),
      },
      goodThing: json['goodThing'] as String? ?? '',
      note: json['note'] as String? ?? '',
    );
  }
}

class JournalSettings {
  const JournalSettings({this.showStreaks = true, this.restDays = 2});

  /// Turn off to hide every count and badge.
  final bool showStreaks;

  /// Days she can skip without her gentle streak ending.
  final int restDays;

  JournalSettings copyWith({bool? showStreaks, int? restDays}) =>
      JournalSettings(
        showStreaks: showStreaks ?? this.showStreaks,
        restDays: restDays ?? this.restDays,
      );

  Map<String, Object?> toJson() =>
      {'showStreaks': showStreaks, 'restDays': restDays};

  factory JournalSettings.fromJson(Map<String, Object?> json) =>
      JournalSettings(
        showStreaks: json['showStreaks'] as bool? ?? true,
        restDays: ((json['restDays'] as int?) ?? 2).clamp(0, 7),
      );
}
