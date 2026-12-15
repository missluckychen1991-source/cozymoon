import 'cycle_models.dart';

/// Yearly checkups and screenings she wants a nudge for.
///
/// The intervals are common starting points (US Preventive Services Task
/// Force and similar groups). Her own doctor's advice always wins, so every
/// interval and due date can be changed.
class Screening {
  const Screening({
    required this.id,
    required this.name,
    required this.emoji,
    required this.intervalMonths,
    required this.hint,
    this.due,
    this.enabled = false,
  });

  final String id;
  final String name;
  final String emoji;
  final int intervalMonths;
  final String hint;

  /// When it is next due, or null when she has not set it.
  final DateTime? due;
  final bool enabled;

  Screening copyWith({
    int? intervalMonths,
    DateTime? due,
    bool clearDue = false,
    bool? enabled,
    String? name,
  }) =>
      Screening(
        id: id,
        name: name ?? this.name,
        emoji: emoji,
        intervalMonths: intervalMonths ?? this.intervalMonths,
        hint: hint,
        due: clearDue ? null : (due ?? this.due),
        enabled: enabled ?? this.enabled,
      );

  /// She had it done on [on]: the next one is due one interval later.
  Screening markDone(DateTime on) => copyWith(
        due: DateTime(on.year, on.month + intervalMonths, on.day),
        enabled: true,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'intervalMonths': intervalMonths,
        'due': due == null ? null : dayKey(due!),
        'enabled': enabled,
      };

  /// Restores saved values onto the preset with the same id.
  Screening withSaved(Map<String, Object?> json) => copyWith(
        name: json['name'] as String?,
        intervalMonths: (json['intervalMonths'] as num?)?.toInt(),
        due: parseDayKey(json['due'] as String? ?? ''),
        clearDue: json['due'] == null,
        enabled: json['enabled'] == true,
      );
}

const screeningPresets = <Screening>[
  Screening(
    id: 'checkup',
    name: 'Yearly checkup',
    emoji: '🩺',
    intervalMonths: 12,
    hint: 'Blood pressure, weight, blood tests and a chat about how you feel.',
  ),
  Screening(
    id: 'wellWoman',
    name: 'Well-woman / pelvic exam',
    emoji: '🌸',
    intervalMonths: 12,
    hint: 'A good time to bring up period changes, pain or perimenopause.',
  ),
  Screening(
    id: 'cervical',
    name: 'Cervical screening (Pap / HPV)',
    emoji: '🔬',
    intervalMonths: 36,
    hint: 'Often every 3 years with a Pap test, or every 5 years with an HPV '
        'test from age 30 to 65.',
  ),
  Screening(
    id: 'mammogram',
    name: 'Mammogram',
    emoji: '🎀',
    intervalMonths: 24,
    hint: 'Usually every 2 years from age 40 to 74.',
  ),
  Screening(
    id: 'boneDensity',
    name: 'Bone density scan (DEXA)',
    emoji: '🦴',
    intervalMonths: 24,
    hint: 'Usually from 65, or earlier after menopause if you have risk '
        'factors like early menopause, low weight or smoking.',
  ),
  Screening(
    id: 'colon',
    name: 'Colon cancer screening',
    emoji: '🌿',
    intervalMonths: 12,
    hint: 'Usually from 45. A yearly stool test, or a colonoscopy every 10 '
        'years (set 120 months).',
  ),
  Screening(
    id: 'skin',
    name: 'Skin check',
    emoji: '☀️',
    intervalMonths: 12,
    hint: 'A quick look at moles and spots, especially if you burn easily.',
  ),
  Screening(
    id: 'dental',
    name: 'Dentist',
    emoji: '🦷',
    intervalMonths: 6,
    hint: 'Gum health can change with hormones too.',
  ),
  Screening(
    id: 'eyes',
    name: 'Eye exam',
    emoji: '👓',
    intervalMonths: 24,
    hint: 'Every 1 to 2 years from your 40s.',
  ),
];
