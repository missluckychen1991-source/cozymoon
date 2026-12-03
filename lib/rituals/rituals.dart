// Daily rituals: small, kind habits she can tick off. Gentle prompts only,
// never medical advice. Everything here is pure so it can be unit-tested.

import '../cycle/reminders.dart' show PlannedReminder;

enum RitualKind { water, nutrients, stretch, breathe, windDown }

class Ritual {
  const Ritual({
    required this.kind,
    required this.emoji,
    required this.title,
    required this.blurb,
    required this.goal,
    required this.hour,
    required this.minute,
    required this.reminderTitle,
    required this.reminderBody,
    this.checklist = const [],
  });

  final RitualKind kind;
  final String emoji;
  final String title;
  final String blurb;

  /// How many small steps make the ritual "done" today.
  final int goal;

  /// Default reminder time.
  final int hour;
  final int minute;
  final String reminderTitle;
  final String reminderBody;

  /// For tick-box rituals: one box per item, stored as bits.
  final List<String> checklist;

  bool get isChecklist => checklist.isNotEmpty;
}

const rituals = <Ritual>[
  Ritual(
    kind: RitualKind.water,
    emoji: '💧',
    title: 'Sip some water',
    blurb:
        'Six cosy glasses through the day. More if it\'s hot or you moved a lot.',
    goal: 6,
    hour: 11,
    minute: 0,
    reminderTitle: 'Water break 💧',
    reminderBody:
        'A glass of water for you. Your skin and your head say thanks.',
  ),
  Ritual(
    kind: RitualKind.nutrients,
    emoji: '🥜',
    title: 'Magnesium & iron bites',
    blurb: 'Two food nudges for steadier energy and calmer cramps.',
    goal: 2,
    hour: 13,
    minute: 0,
    reminderTitle: 'A little nourishing nudge 🥜',
    reminderBody: 'Seeds, beans or greens today? Tiny bites count.',
    checklist: [
      'Magnesium-friendly bite: pumpkin seeds, almonds, dark chocolate, spinach or beans',
      'Iron-friendly bite: lentils, beans, tofu, leafy greens or meat if you eat it, with a squeeze of citrus to help absorb it',
    ],
  ),
  Ritual(
    kind: RitualKind.stretch,
    emoji: '🧘',
    title: 'Three-minute stretch',
    blurb: 'Undo the desk hunch. A new little routine each day.',
    goal: 1,
    hour: 16,
    minute: 0,
    reminderTitle: 'Stretch o\'clock 🧘',
    reminderBody: 'Three minutes to roll your shoulders and wake up your hips.',
  ),
  Ritual(
    kind: RitualKind.breathe,
    emoji: '🌬️',
    title: 'Breathe slowly',
    blurb: 'One, three or five minutes. In for 4, out for 6.',
    goal: 1,
    hour: 18,
    minute: 30,
    reminderTitle: 'Breathing break 🌬️',
    reminderBody: 'One slow minute. In for 4, out for 6.',
  ),
  Ritual(
    kind: RitualKind.windDown,
    emoji: '🌙',
    title: 'Sleep wind-down',
    blurb: 'A soft landing for the day, about 30 minutes before bed.',
    goal: 4,
    hour: 21,
    minute: 30,
    reminderTitle: 'Time to wind down 🌙',
    reminderBody: 'Lights low, something warm, and a slow breath or two.',
    checklist: [
      'Screens down, or at least on night mode',
      'Lights dimmed and the room a little cooler',
      'Something warm and caffeine-free',
      'A few slow breaths or a few pages of a book',
    ],
  ),
];

Ritual ritualFor(RitualKind kind) => rituals.firstWhere((r) => r.kind == kind);

const nutrientNote =
    'These are food ideas, not supplement advice. If your doctor suggested a '
    'magnesium or iron supplement, let this be your reminder to take it the way '
    'they told you. Please don\'t start iron supplements without checking '
    'first, as too much iron can be harmful.';

/// Short stretch routines; she gets a different one each day.
const stretchRoutines = <(String, List<String>)>[
  (
    'Desk undo',
    [
      'Roll your shoulders back slowly, 10 times.',
      'Drop your right ear toward your right shoulder. Breathe for 20 seconds. Switch.',
      'Clasp your hands behind your back, open your chest and look up gently. 20 seconds.',
      'Sit tall and twist to the right, hand on the chair back. 20 seconds each side.',
    ]
  ),
  (
    'Happy hips',
    [
      'Kneel on a cushion, step one foot forward and sink gently into a hip stretch. 30 seconds each side.',
      'On hands and knees, arch and round your back slowly (cat-cow), 8 times.',
      'Sit back toward your heels with arms stretched forward (child\'s pose). 30 seconds.',
    ]
  ),
  (
    'Gentle wake-up',
    [
      'Reach both arms overhead and stretch tall like a cat. 3 big breaths.',
      'Lean gently to the left, then the right. 15 seconds each.',
      'Soft forward fold, knees bent, head heavy. 30 seconds.',
      'Roll up slowly, one bump of the spine at a time.',
    ]
  ),
];

(String, List<String>) stretchFor(DateTime day) =>
    stretchRoutines[_dayNumber(day) % stretchRoutines.length];

int _dayNumber(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

// ---------------- her choices ----------------

class RitualPref {
  const RitualPref(
      {this.shown = true,
      this.remind = false,
      required this.hour,
      required this.minute});

  final bool shown;
  final bool remind;
  final int hour;
  final int minute;

  RitualPref copyWith({bool? shown, bool? remind, int? hour, int? minute}) =>
      RitualPref(
        shown: shown ?? this.shown,
        remind: remind ?? this.remind,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
      );

  Map<String, Object?> toJson() =>
      {'shown': shown, 'remind': remind, 'hour': hour, 'minute': minute};

  factory RitualPref.fromJson(Map<String, Object?> j, Ritual r) => RitualPref(
        shown: j['shown'] as bool? ?? true,
        remind: j['remind'] as bool? ?? false,
        hour: ((j['hour'] as num?)?.toInt() ?? r.hour).clamp(0, 23),
        minute: ((j['minute'] as num?)?.toInt() ?? r.minute).clamp(0, 59),
      );
}

class RitualSettings {
  RitualSettings([Map<RitualKind, RitualPref>? prefs])
      : prefs = {
          for (final r in rituals)
            r.kind:
                prefs?[r.kind] ?? RitualPref(hour: r.hour, minute: r.minute),
        };

  final Map<RitualKind, RitualPref> prefs;

  RitualPref operator [](RitualKind k) => prefs[k]!;

  RitualSettings withPref(RitualKind k, RitualPref p) =>
      RitualSettings({...prefs, k: p});

  List<Ritual> get shown => [
        for (final r in rituals)
          if (this[r.kind].shown) r
      ];

  Map<String, Object?> toJson() =>
      {for (final e in prefs.entries) e.key.name: e.value.toJson()};

  factory RitualSettings.fromJson(Map<String, Object?> json) => RitualSettings({
        for (final r in rituals)
          if (json[r.kind.name] is Map)
            r.kind: RitualPref.fromJson(
                Map<String, Object?>.from(json[r.kind.name] as Map), r),
      });
}

// ---------------- today's progress ----------------

/// Steps done today for one ritual. Checklists store ticked boxes as bits.
int stepsDone(Ritual r, int value) {
  if (!r.isChecklist) return value.clamp(0, r.goal);
  var n = 0;
  for (var i = 0; i < r.checklist.length; i++) {
    if (value & (1 << i) != 0) n++;
  }
  return n;
}

bool isDone(Ritual r, int value) => stepsDone(r, value) >= r.goal;

bool isTicked(int value, int index) => value & (1 << index) != 0;

int toggleTick(int value, int index) => value ^ (1 << index);

// ---------------- reminders ----------------

const ritualBaseId = 1000;
const ritualIdLimit = 2000;
const ritualReminderDays = 7;

/// One notification per chosen ritual per day for the next week. Today's is
/// skipped once she has already done that ritual. Re-planned whenever the
/// app opens or she changes a setting.
List<PlannedReminder> planRitualReminders({
  required RitualSettings settings,
  required Map<RitualKind, int> today,
  required DateTime now,
}) {
  final out = <PlannedReminder>[];
  for (final r in rituals) {
    final p = settings[r.kind];
    if (!p.shown || !p.remind) continue;
    for (var day = 0; day <= ritualReminderDays; day++) {
      final when =
          DateTime(now.year, now.month, now.day + day, p.hour, p.minute);
      if (!when.isAfter(now)) continue;
      if (day == 0 && isDone(r, today[r.kind] ?? 0)) continue;
      out.add(PlannedReminder(
        id: ritualBaseId + r.kind.index * 10 + day,
        when: when,
        title: r.reminderTitle,
        body: r.reminderBody,
      ));
    }
  }
  return out;
}

// ---------------- breathing pace ----------------

const breatheIn = Duration(seconds: 4);
const breatheOut = Duration(seconds: 6);

/// Where she is in the 4-in, 6-out rhythm after [elapsed].
/// Returns whether she is breathing in and how far through that half (0..1).
({bool inhale, double progress}) breathPhaseAt(Duration elapsed) {
  final cycle = breatheIn + breatheOut;
  final t = elapsed.inMilliseconds % cycle.inMilliseconds;
  if (t < breatheIn.inMilliseconds) {
    return (inhale: true, progress: t / breatheIn.inMilliseconds);
  }
  return (
    inhale: false,
    progress: (t - breatheIn.inMilliseconds) / breatheOut.inMilliseconds
  );
}
