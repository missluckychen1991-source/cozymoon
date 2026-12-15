/// What she logs for one day in the period tracker.
///
/// Everything here is plain data with JSON helpers, so it can live in the
/// on-phone cache and, if she turns backup on, in her private cloud space.
library;

enum FlowLevel { none, spotting, light, medium, heavy, veryHeavy }

extension FlowInfo on FlowLevel {
  String get label => switch (this) {
        FlowLevel.none => 'None',
        FlowLevel.spotting => 'Spotting',
        FlowLevel.light => 'Light',
        FlowLevel.medium => 'Medium',
        FlowLevel.heavy => 'Heavy',
        FlowLevel.veryHeavy => 'Very heavy',
      };

  String get emoji => switch (this) {
        FlowLevel.none => '⚪',
        FlowLevel.spotting => '🔸',
        FlowLevel.light => '💧',
        FlowLevel.medium => '💧💧',
        FlowLevel.heavy => '💧💧💧',
        FlowLevel.veryHeavy => '🌊',
      };

  /// Spotting alone does not count as a period day.
  bool get isBleeding => index >= FlowLevel.light.index;
}

enum Symptom {
  cramps,
  headache,
  bloating,
  tenderBreasts,
  backache,
  acne,
  tired,
  cravings,
  nausea,
  hotFlash,
  nightSweats,
  poorSleep,
  brainFog,
  jointAches,
  dryness,
  palpitations,
}

extension SymptomInfo on Symptom {
  String get label => switch (this) {
        Symptom.cramps => 'Cramps',
        Symptom.headache => 'Headache',
        Symptom.bloating => 'Bloating',
        Symptom.tenderBreasts => 'Tender breasts',
        Symptom.backache => 'Backache',
        Symptom.acne => 'Breakouts',
        Symptom.tired => 'Tired',
        Symptom.cravings => 'Cravings',
        Symptom.nausea => 'Nausea',
        Symptom.hotFlash => 'Hot flash',
        Symptom.nightSweats => 'Night sweats',
        Symptom.poorSleep => 'Poor sleep',
        Symptom.brainFog => 'Brain fog',
        Symptom.jointAches => 'Achy joints',
        Symptom.dryness => 'Dryness',
        Symptom.palpitations => 'Racing heart',
      };

  /// Symptoms that often show up in perimenopause, grouped in the log sheet.
  bool get isMidlife => const {
        Symptom.hotFlash,
        Symptom.nightSweats,
        Symptom.poorSleep,
        Symptom.brainFog,
        Symptom.jointAches,
        Symptom.dryness,
        Symptom.palpitations,
      }.contains(this);
}

enum Mood { calm, happy, energetic, low, irritable, anxious, teary }

extension MoodInfo on Mood {
  String get label => switch (this) {
        Mood.calm => 'Calm',
        Mood.happy => 'Happy',
        Mood.energetic => 'Energetic',
        Mood.low => 'Low',
        Mood.irritable => 'Irritable',
        Mood.anxious => 'Anxious',
        Mood.teary => 'Teary',
      };

  String get emoji => switch (this) {
        Mood.calm => '😌',
        Mood.happy => '😊',
        Mood.energetic => '⚡',
        Mood.low => '😔',
        Mood.irritable => '😤',
        Mood.anxious => '😟',
        Mood.teary => '🥲',
      };
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Whole calendar days from [a] to [b], safe across daylight-saving changes.
int daysBetween(DateTime a, DateTime b) => DateTime.utc(b.year, b.month, b.day)
    .difference(DateTime.utc(a.year, a.month, a.day))
    .inDays;

DateTime addDays(DateTime d, int days) =>
    DateTime(d.year, d.month, d.day + days);

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime? parseDayKey(String key) {
  final parts = key.split('-');
  if (parts.length != 3) return null;
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) return null;
  return DateTime(y, m, d);
}

T _byName<T extends Enum>(List<T> values, Object? name, T fallback) =>
    values.where((v) => v.name == name).firstOrNull ?? fallback;

class DayLog {
  DayLog({
    required DateTime date,
    this.flow = FlowLevel.none,
    this.symptoms = const {},
    this.moods = const {},
    this.pain,
    this.note,
    DateTime? updatedAt,
  })  : date = dateOnly(date),
        updatedAt = updatedAt ?? DateTime.now();

  final DateTime date;
  final FlowLevel flow;
  final Set<Symptom> symptoms;
  final Set<Mood> moods;

  /// 0 (none) to 10 (worst), or null when not logged.
  final int? pain;
  final String? note;
  final DateTime updatedAt;

  String get key => dayKey(date);

  bool get isEmpty =>
      flow == FlowLevel.none &&
      symptoms.isEmpty &&
      moods.isEmpty &&
      pain == null &&
      (note == null || note!.trim().isEmpty);

  DayLog copyWith({
    FlowLevel? flow,
    Set<Symptom>? symptoms,
    Set<Mood>? moods,
    int? pain,
    bool clearPain = false,
    String? note,
  }) =>
      DayLog(
        date: date,
        flow: flow ?? this.flow,
        symptoms: symptoms ?? this.symptoms,
        moods: moods ?? this.moods,
        pain: clearPain ? null : (pain ?? this.pain),
        note: note ?? this.note,
      );

  Map<String, Object?> toJson() => {
        'date': key,
        'flow': flow.name,
        'symptoms': [for (final s in symptoms) s.name],
        'moods': [for (final m in moods) m.name],
        'pain': pain,
        'note': note,
        'updatedAt': updatedAt.toIso8601String(),
      };

  static DayLog? fromJson(Map<String, Object?> json) {
    final date = parseDayKey(json['date'] as String? ?? '');
    if (date == null) return null;
    List<Object?> list(Object? v) => v is List ? v : const [];
    return DayLog(
      date: date,
      flow: _byName(FlowLevel.values, json['flow'], FlowLevel.none),
      symptoms: {
        for (final s in list(json['symptoms']))
          if (Symptom.values.any((v) => v.name == s))
            _byName(Symptom.values, s, Symptom.cramps),
      },
      moods: {
        for (final m in list(json['moods']))
          if (Mood.values.any((v) => v.name == m))
            _byName(Mood.values, m, Mood.calm),
      },
      pain: (json['pain'] as num?)?.toInt().clamp(0, 10),
      note: json['note'] as String?,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? ''),
    );
  }
}

/// One period: the first and last bleeding day (both included).
class Period {
  const Period(this.start, this.end);
  final DateTime start;
  final DateTime end;

  int get length => daysBetween(start, end) + 1;

  @override
  bool operator ==(Object other) =>
      other is Period && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'Period(${dayKey(start)} to ${dayKey(end)})';
}

/// Where she is in life. Changes how wide the forecast is and how notes read.
enum LifeStage { cycling, perimenopause, menopause, notSure }

extension LifeStageInfo on LifeStage {
  String get label => switch (this) {
        LifeStage.cycling => 'Regular-ish cycles',
        LifeStage.perimenopause => 'Perimenopause (cycles changing)',
        LifeStage.menopause => 'Menopause (no period for 12+ months)',
        LifeStage.notSure => 'Not sure',
      };
}
