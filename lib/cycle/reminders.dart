import 'cycle_models.dart';
import 'forecast.dart';
import 'screenings.dart';

/// Her reminder choices. Each kind can be turned on or off on its own.
class ReminderSettings {
  const ReminderSettings({
    this.periodSoon = true,
    this.periodSoonDaysBefore = 2,
    this.logToday = false,
    this.logHour = 20,
    this.logMinute = 0,
    this.screenings = true,
    this.discreet = true,
  });

  final bool periodSoon;
  final int periodSoonDaysBefore;
  final bool logToday;
  final int logHour;
  final int logMinute;

  /// Master switch for checkup and screening nudges (each one also has its own).
  final bool screenings;

  /// Lock-screen friendly wording that never says "period".
  final bool discreet;

  ReminderSettings copyWith({
    bool? periodSoon,
    int? periodSoonDaysBefore,
    bool? logToday,
    int? logHour,
    int? logMinute,
    bool? screenings,
    bool? discreet,
  }) =>
      ReminderSettings(
        periodSoon: periodSoon ?? this.periodSoon,
        periodSoonDaysBefore: periodSoonDaysBefore ?? this.periodSoonDaysBefore,
        logToday: logToday ?? this.logToday,
        logHour: logHour ?? this.logHour,
        logMinute: logMinute ?? this.logMinute,
        screenings: screenings ?? this.screenings,
        discreet: discreet ?? this.discreet,
      );

  Map<String, Object?> toJson() => {
        'periodSoon': periodSoon,
        'periodSoonDaysBefore': periodSoonDaysBefore,
        'logToday': logToday,
        'logHour': logHour,
        'logMinute': logMinute,
        'screenings': screenings,
        'discreet': discreet,
      };

  factory ReminderSettings.fromJson(Map<String, Object?> json) =>
      ReminderSettings(
        periodSoon: json['periodSoon'] as bool? ?? true,
        periodSoonDaysBefore:
            ((json['periodSoonDaysBefore'] as num?)?.toInt() ?? 2).clamp(1, 7),
        logToday: json['logToday'] as bool? ?? false,
        logHour: ((json['logHour'] as num?)?.toInt() ?? 20).clamp(0, 23),
        logMinute: ((json['logMinute'] as num?)?.toInt() ?? 0).clamp(0, 59),
        screenings: json['screenings'] as bool? ?? true,
        discreet: json['discreet'] as bool? ?? true,
      );
}

/// One notification to schedule.
class PlannedReminder {
  const PlannedReminder({
    required this.id,
    required this.when,
    required this.title,
    required this.body,
  });

  final int id;
  final DateTime when;
  final String title;
  final String body;

  @override
  String toString() => 'PlannedReminder($id, $when, $title)';
}

const periodSoonId = 1;
const logTodayBaseId = 10;
const logTodayDays = 30;
const screeningBaseId = 100;

String _shortDate(DateTime d) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return '${months[d.month - 1]} ${d.day}';
}

/// Works out every notification from the forecast and her choices.
/// Pure, so it is unit-tested; the platform service only schedules the list.
List<PlannedReminder> planReminders({
  required Forecast forecast,
  required ReminderSettings settings,
  required List<Screening> screenings,
  required DateTime now,
}) {
  final out = <PlannedReminder>[];

  final next = forecast.nextStart;
  if (settings.periodSoon && next != null && forecast.daysLate == 0) {
    final day =
        addDays(forecast.earliest ?? next, -settings.periodSoonDaysBefore);
    final when = DateTime(day.year, day.month, day.day, 9);
    if (when.isAfter(now)) {
      out.add(PlannedReminder(
        id: periodSoonId,
        when: when,
        title: 'A little heads-up from CozyMoon 🌙',
        body: settings.discreet
            ? 'Cozy days may be close. Maybe tuck a few comforts in your bag 💛'
            : 'Your period may start around ${_shortDate(next)}. '
                'Pack your kit and be gentle with yourself 💛',
      ));
    }
  }

  if (settings.logToday) {
    // One notification per day for the next [logTodayDays] days. They are
    // re-planned every time the app opens, and plain one-off times stay
    // correct across daylight-saving changes.
    for (var i = 0; i <= logTodayDays; i++) {
      final when = DateTime(now.year, now.month, now.day + i, settings.logHour,
          settings.logMinute);
      if (!when.isAfter(now)) continue;
      if (out
              .where((r) => r.id >= logTodayBaseId && r.id < screeningBaseId)
              .length >=
          logTodayDays) {
        break;
      }
      out.add(PlannedReminder(
        id: logTodayBaseId + i,
        when: when,
        title: 'How was today? 🫖',
        body: settings.discreet
            ? 'Ten seconds to check in with yourself.'
            : 'Ten seconds to log your flow, mood and symptoms.',
      ));
    }
  }

  if (settings.screenings) {
    for (var i = 0; i < screenings.length; i++) {
      final s = screenings[i];
      final due = s.due;
      if (!s.enabled || due == null) continue;
      final weekBefore = DateTime(due.year, due.month, due.day - 7, 10);
      final onDay = DateTime(due.year, due.month, due.day, 10);
      if (weekBefore.isAfter(now)) {
        out.add(PlannedReminder(
          id: screeningBaseId + i * 2,
          when: weekBefore,
          title: '${s.emoji} ${s.name} next week',
          body: 'A good moment to book it. Future you says thank you.',
        ));
      }
      if (onDay.isAfter(now)) {
        out.add(PlannedReminder(
          id: screeningBaseId + i * 2 + 1,
          when: onDay,
          title: '${s.emoji} ${s.name} is due',
          body: 'Booked it already? Mark it done in CozyMoon and I will '
              'remind you next time.',
        ));
      }
    }
  }
  return out;
}
