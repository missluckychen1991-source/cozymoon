import 'package:flutter/material.dart';

import '../app_state.dart';
import '../cycle/cycle_models.dart';
import '../cycle/cycle_store.dart';
import '../cycle/forecast.dart';
import '../theme.dart';
import '../widgets/self_care_card.dart';
import 'cycle_settings_screen.dart';
import 'day_log_sheet.dart';
import 'home_shell.dart';
import 'insights_screen.dart';
import 'visit_summary_sheet.dart';

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', //
  'July', 'August', 'September', 'October', 'November', 'December',
];

String shortDate(DateTime d) =>
    '${_months[d.month - 1].substring(0, 3)} ${d.day}';

/// The period tracker: forecast, gentle notes and a calendar to log on.
class CycleScreen extends StatefulWidget {
  const CycleScreen({super.key});

  @override
  State<CycleScreen> createState() => _CycleScreenState();
}

class _CycleScreenState extends State<CycleScreen> {
  DateTime? _month;

  Future<void> _openDay(CycleController c, DateTime day) async {
    if (day.isAfter(c.today)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              "That day hasn't happened yet. I'll keep it cozy for you.")));
      return;
    }
    await showDayLogSheet(context, c, day);
  }

  /// The Cozy Nook tab, where the calm videos live.
  static const _nookTab = 3;

  void _openNook() =>
      context.findAncestorStateOfType<HomeShellState>()?.goTo(_nookTab);

  void _openInsights(CycleController c) {
    final shell = context.findAncestorStateOfType<HomeShellState>();
    Navigator.of(context).push(MaterialPageRoute(
      builder: (route) => InsightsScreen(
        controller: c,
        onOpenNook: () {
          Navigator.of(route).pop();
          shell?.goTo(_nookTab);
        },
      ),
    ));
  }

  Future<void> _logDates(CycleController c) async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(c.today.year - 2),
      lastDate: c.today,
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      helpText: 'Pick the first and last day of a period',
    );
    if (range != null) await c.logPeriod(range.start, range.end);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context).cycleTracker;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final f = c.forecast;
        final month = _month ?? DateTime(c.today.year, c.today.month);
        return Scaffold(
          appBar: AppBar(
            title: const Text('My Cycle 🌙'),
            actions: [
              IconButton(
                key: const Key('cycle-settings'),
                tooltip: 'Cycle settings, reminders and privacy',
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => CycleSettingsScreen(controller: c))),
                icon: const Icon(Icons.tune),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              _ForecastCard(controller: c, forecast: f),
              // What needs attention soon comes before the buttons.
              for (final n in f.notes.where((n) => n.urgent)) ...[
                const SizedBox(height: 12),
                _NoteCard(note: n),
              ],
              const SizedBox(height: 12),
              _QuickActions(
                controller: c,
                forecast: f,
                onLogDates: () => _logDates(c),
                onLogToday: () => _openDay(c, c.today),
              ),
              for (final n in f.notes.where((n) => !n.urgent)) ...[
                const SizedBox(height: 12),
                _NoteCard(note: n),
              ],
              if (f.notes.isNotEmpty)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    key: const Key('notes-visit-summary'),
                    onPressed: () => showVisitSummarySheet(context, c),
                    icon: const Icon(Icons.description_outlined),
                    label: const Text('Make a doctor-visit summary'),
                  ),
                ),
              if (c.shouldOfferReminders) ...[
                const SizedBox(height: 12),
                _ReminderOffer(controller: c),
              ],
              const SizedBox(height: 12),
              SelfCareCard(
                controller: c,
                count: 2,
                onOpenNook: _openNook,
                onMore: () => _openInsights(c),
              ),
              if (c.syncError != null) ...[
                const SizedBox(height: 12),
                Text('☁️ ${c.syncError!}',
                    style: Theme.of(context).textTheme.bodySmall),
              ],
              const SizedBox(height: 16),
              CycleCalendar(
                month: month,
                controller: c,
                forecast: f,
                onMonth: (m) => setState(() => _month = m),
                onDay: (d) => _openDay(c, d),
              ),
              const SizedBox(height: 8),
              _Legend(showFertile: c.settings.showFertile),
              if (f.cycleLengths.isNotEmpty) ...[
                const SizedBox(height: 16),
                _History(forecast: f),
              ],
              const SizedBox(height: 20),
              Text(
                'Forecasts are estimates from your own logs, not medical advice '
                'and not birth control. Your logs stay on this phone unless you '
                'turn on private backup.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ForecastCard extends StatelessWidget {
  const _ForecastCard({required this.controller, required this.forecast});
  final CycleController controller;
  final Forecast forecast;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final f = forecast;
    final scheme = Theme.of(context).colorScheme;

    final List<Widget> lines;
    if (!f.hasData) {
      lines = [
        Text('Let\'s get to know your rhythm', style: t.titleLarge),
        const SizedBox(height: 6),
        const Text(
            'Log your last period (or a few past ones) and I\'ll guess when '
            'the next one is coming. The more you log, the better I get.'),
      ];
    } else {
      final today = controller.today;
      final untilNext = daysBetween(today, f.nextStart!);
      final String headline;
      if (f.onPeriod) {
        headline = 'Period day ${f.cycleDay} 🩸';
      } else if (f.daysLate > 0) {
        headline =
            '${f.daysLate} ${f.daysLate == 1 ? 'day' : 'days'} later than expected';
      } else if (untilNext <= 0) {
        headline = 'Your period could start any day';
      } else {
        headline =
            'Next period in about $untilNext ${untilNext == 1 ? 'day' : 'days'}';
      }
      lines = [
        Text(headline,
            key: const Key('forecast-headline'), style: t.titleLarge),
        const SizedBox(height: 6),
        if (!f.onPeriod)
          Text(
            'Most likely ${shortDate(f.earliest!)} to ${shortDate(f.latest!)} '
            '(around ${shortDate(f.nextStart!)})',
            key: const Key('forecast-range'),
            style: t.bodyLarge,
          )
        else if (f.earliest!.isAfter(today))
          Text(
              'Next one likely ${shortDate(f.earliest!)} to ${shortDate(f.latest!)}',
              style: t.bodyLarge),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _Pill('Cycle day ${f.cycleDay}'),
          _Pill(f.confidence.label, key: const Key('forecast-confidence')),
          _Pill(f.cyclesUsed == 0
              ? 'Using your typical ${f.roundedCycle} days'
              : 'Average ${f.roundedCycle} days · ${f.cyclesUsed} '
                  '${f.cyclesUsed == 1 ? 'cycle' : 'cycles'}'),
        ]),
        if (f.daysLate > 0) ...[
          const SizedBox(height: 10),
          const Text(
              'Stress, travel, illness, new medicines and perimenopause can all '
              'shift a period. If there is any chance of pregnancy, a test can '
              'clear that up. If it keeps happening, mention it to a doctor.'),
        ] else if (f.confidence == Confidence.low) ...[
          const SizedBox(height: 10),
          Text(
            f.irregular
                ? 'Your cycles have been changing a lot, so this is a rough '
                    'guess with a wide window. That\'s okay, I\'ll keep learning.'
                : 'Log a couple more periods and this guess will get sharper.',
          ),
        ],
        if (controller.settings.showFertile &&
            f.fertileStart != null &&
            !f.onPeriod &&
            f.daysLate == 0) ...[
          const SizedBox(height: 10),
          Text(
            '🌿 Fertile window (estimate): ${shortDate(f.fertileStart!)} to '
            '${shortDate(f.fertileEnd!)}. Not reliable as birth control.',
            key: const Key('fertile-window'),
            style: t.bodySmall,
          ),
        ],
      ];
    }
    return Card(
      color: scheme.primary.withValues(alpha: 0.1),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: lines),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(text, style: Theme.of(context).textTheme.labelLarge),
      );
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({
    required this.controller,
    required this.forecast,
    required this.onLogDates,
    required this.onLogToday,
  });
  final CycleController controller;
  final Forecast forecast;
  final VoidCallback onLogDates;
  final VoidCallback onLogToday;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final today = c.today;
    final bleedingToday = c.logFor(today)?.flow.isBleeding ?? false;
    final Widget main;
    if (forecast.onPeriod && !bleedingToday) {
      main = Column(children: [
        FilledButton.icon(
          key: const Key('still-bleeding'),
          onPressed: () => c.saveDay((c.logFor(today) ?? DayLog(date: today))
              .copyWith(flow: FlowLevel.medium)),
          icon: const Icon(Icons.water_drop_outlined),
          label: const Text('Still on my period today'),
        ),
        const SizedBox(height: 4),
        Text('If it\'s over, there\'s nothing to do 💛',
            style: Theme.of(context).textTheme.bodySmall),
      ]);
    } else if (forecast.onPeriod && (forecast.cycleDay ?? 1) >= 2) {
      main = OutlinedButton.icon(
        key: const Key('period-ended'),
        onPressed: () => c.endPeriodOn(addDays(today, -1)),
        icon: const Icon(Icons.check_circle_outline),
        label: const Text('Oops, it actually ended yesterday'),
      );
    } else {
      main = FilledButton.icon(
        key: const Key('period-started'),
        onPressed: bleedingToday ? null : () => c.logPeriod(today, today),
        icon: const Icon(Icons.water_drop_outlined),
        label: Text(bleedingToday
            ? 'Period logged for today'
            : 'My period started today'),
      );
    }
    return Column(children: [
      main,
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
          child: OutlinedButton(
            key: const Key('log-dates'),
            onPressed: onLogDates,
            child: const Text('Log past dates'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton(
            key: const Key('log-today'),
            onPressed: onLogToday,
            child: const Text('How I feel today'),
          ),
        ),
      ]),
    ]);
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({required this.note});
  final HealthNote note;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final color = note.urgent ? CozyColors.terracotta : CozyColors.amber;
    return Card(
      key: Key('note-${note.kind.name}'),
      color: color.withValues(alpha: 0.16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(note.urgent ? '🩺' : '💛', style: const TextStyle(fontSize: 22)),
          const SizedBox(width: 12),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(note.title, style: t.titleSmall),
              const SizedBox(height: 4),
              Text(note.body),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Asks before the phone's own permission pop-up, so it makes sense.
class _ReminderOffer extends StatelessWidget {
  const _ReminderOffer({required this.controller});
  final CycleController controller;

  Future<void> _turnOn(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final allowed = await controller.acceptReminders();
    messenger.showSnackBar(SnackBar(
        content: Text(allowed
            ? 'Done. I\'ll nudge you before your next period 💛'
            : remindersBlockedText)));
  }

  @override
  Widget build(BuildContext context) => Card(
        key: const Key('reminder-offer'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('🔔 Want a heads-up before your next period?',
                style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 4),
            const Text('Your phone will ask if CozyMoon may send '
                'notifications. The wording stays discreet.'),
            OverflowBar(alignment: MainAxisAlignment.end, children: [
              TextButton(
                key: const Key('reminder-offer-no'),
                onPressed: controller.declineReminders,
                child: const Text('No thanks'),
              ),
              TextButton(
                key: const Key('reminder-offer-yes'),
                onPressed: () => _turnOn(context),
                child: const Text('Yes, remind me'),
              ),
            ]),
          ]),
        ),
      );
}

/// A month grid: logged period days, predicted days and the fertile window.
class CycleCalendar extends StatelessWidget {
  const CycleCalendar({
    super.key,
    required this.month,
    required this.controller,
    required this.forecast,
    required this.onMonth,
    required this.onDay,
  });

  final DateTime month;
  final CycleController controller;
  final Forecast forecast;
  final ValueChanged<DateTime> onMonth;
  final ValueChanged<DateTime> onDay;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final today = controller.today;
    final predicted = forecast.daysLate > 0
        ? const <DateTime>{}
        : forecast.predictedPeriodDays();
    final fertile = controller.settings.showFertile && forecast.daysLate == 0
        ? forecast.predictedFertileDays()
        : const <DateTime>{};

    final first = DateTime(month.year, month.month);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final leading = first.weekday % 7; // Sunday first
    final cells = leading + daysInMonth;
    final rows = (cells / 7).ceil();

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
        child: Column(children: [
          Row(children: [
            IconButton(
              tooltip: 'Previous month',
              onPressed: () => onMonth(DateTime(month.year, month.month - 1)),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text('${_months[month.month - 1]} ${month.year}',
                  key: const Key('calendar-month'),
                  textAlign: TextAlign.center,
                  style: t.titleMedium),
            ),
            IconButton(
              tooltip: 'Next month',
              onPressed: () => onMonth(DateTime(month.year, month.month + 1)),
              icon: const Icon(Icons.chevron_right),
            ),
          ]),
          Row(children: [
            for (final d in const ['S', 'M', 'T', 'W', 'T', 'F', 'S'])
              Expanded(
                  child: Center(
                      child: Text(d,
                          style: t.labelMedium?.copyWith(
                              color:
                                  scheme.onSurface.withValues(alpha: 0.6))))),
          ]),
          const SizedBox(height: 4),
          for (var r = 0; r < rows; r++)
            Row(children: [
              for (var col = 0; col < 7; col++)
                Expanded(child: () {
                  final dayNum = r * 7 + col - leading + 1;
                  if (dayNum < 1 || dayNum > daysInMonth) {
                    return const SizedBox(height: 46);
                  }
                  final day = DateTime(month.year, month.month, dayNum);
                  return _DayCell(
                    day: day,
                    log: controller.logFor(day),
                    isToday: day == today,
                    predicted: predicted.contains(day) && day.isAfter(today),
                    fertile: fertile.contains(day) && !day.isBefore(today),
                    onTap: () => onDay(day),
                  );
                }()),
            ]),
        ]),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.log,
    required this.isToday,
    required this.predicted,
    required this.fertile,
    required this.onTap,
  });

  final DateTime day;
  final DayLog? log;
  final bool isToday;
  final bool predicted;
  final bool fertile;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bleeding = log?.flow.isBleeding ?? false;
    final spotting = log?.flow == FlowLevel.spotting;
    final hasNotes = log != null &&
        (log!.symptoms.isNotEmpty ||
            log!.moods.isNotEmpty ||
            log!.pain != null ||
            (log!.note?.isNotEmpty ?? false));

    Color? fill;
    Border? border;
    var textColor = scheme.onSurface;
    if (bleeding) {
      fill = CozyColors.terracotta;
      textColor = Colors.white;
    } else if (predicted) {
      fill = CozyColors.terracotta.withValues(alpha: 0.15);
      border = Border.all(color: CozyColors.terracotta.withValues(alpha: 0.6));
    } else if (fertile) {
      fill = CozyColors.sage.withValues(alpha: 0.22);
    } else if (spotting) {
      border = Border.all(color: CozyColors.terracotta, width: 1.5);
    }
    if (isToday && !bleeding) {
      border = Border.all(color: scheme.onSurface, width: 2);
    }

    final label = [
      '${day.day}',
      if (bleeding) 'period day',
      if (spotting) 'spotting',
      if (predicted) 'predicted period',
      if (fertile) 'fertile window estimate',
      if (isToday) 'today',
    ].join(', ');

    return Semantics(
      label: label,
      button: true,
      child: InkWell(
        key: Key('day-${dayKey(day)}'),
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          height: 46,
          child: Center(
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                  color: fill, border: border, shape: BoxShape.circle),
              child: Stack(alignment: Alignment.center, children: [
                Text('${day.day}',
                    style: TextStyle(
                        color: textColor,
                        fontWeight:
                            isToday ? FontWeight.w700 : FontWeight.w500)),
                if (hasNotes)
                  Positioned(
                    bottom: 3,
                    child: Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                          color: bleeding ? Colors.white : CozyColors.amber,
                          shape: BoxShape.circle),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.showFertile});
  final bool showFertile;

  @override
  Widget build(BuildContext context) {
    Widget item(Color fill, String text, {Color? border}) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: fill,
                shape: BoxShape.circle,
                border: border == null ? null : Border.all(color: border),
              ),
            ),
            const SizedBox(width: 6),
            Text(text, style: Theme.of(context).textTheme.bodySmall),
          ],
        );
    return Wrap(
        spacing: 14,
        runSpacing: 6,
        alignment: WrapAlignment.center,
        children: [
          item(CozyColors.terracotta, 'Period'),
          item(CozyColors.terracotta.withValues(alpha: 0.15), 'Predicted',
              border: CozyColors.terracotta.withValues(alpha: 0.6)),
          if (showFertile)
            item(CozyColors.sage.withValues(alpha: 0.22), 'Fertile (estimate)'),
          item(CozyColors.amber, 'Notes logged'),
        ]);
  }
}

class _History extends StatelessWidget {
  const _History({required this.forecast});
  final Forecast forecast;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final lengths = forecast.cycleLengths;
    final maxLen = lengths.reduce((a, b) => a > b ? a : b).toDouble();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Recent cycles', style: t.titleMedium),
          const SizedBox(height: 4),
          Text('Days between period starts, oldest to newest',
              style: t.bodySmall),
          const SizedBox(height: 12),
          SizedBox(
            height: 110,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final l in lengths)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text('$l', style: t.labelMedium),
                          const SizedBox(height: 4),
                          Container(
                            height: 70 * (l / maxLen),
                            decoration: BoxDecoration(
                              color: (l < 24 || l > 38)
                                  ? CozyColors.amber
                                  : CozyColors.sage,
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}
