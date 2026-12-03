import 'package:flutter/material.dart';

import '../cycle/cycle_models.dart';
import '../cycle/cycle_store.dart';
import '../insights/patterns.dart';
import '../insights/perimenopause.dart';
import '../insights/phase_map.dart';
import '../theme.dart';
import '../widgets/self_care_card.dart';
import 'cycle_screen.dart' show shortDate;
import 'visit_summary_sheet.dart';

/// Patterns, monthly trends, perimenopause mode, self-care and the
/// doctor-visit summary. Everything is worked out on the phone.
class InsightsScreen extends StatelessWidget {
  const InsightsScreen(
      {super.key, required this.controller, required this.onOpenNook});
  final CycleController controller;
  final VoidCallback onOpenNook;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final c = controller;
        final logs = c.logs.values.toList();
        final periods = c.periods;
        final patterns = findPatterns(logs, periods, today: c.today);
        final trend = monthlyTrend(logs, today: c.today);
        final peri = PerimenopauseReport.from(logs, periods, today: c.today);
        return Scaffold(
          appBar: AppBar(title: const Text('My Patterns ✨')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              SelfCareCard(controller: c, onOpenNook: onOpenNook, count: 4),
              const SizedBox(height: 12),
              _PatternsCard(controller: c, patterns: patterns),
              const SizedBox(height: 12),
              MonthlyTrendCard(months: trend),
              const SizedBox(height: 12),
              _PerimenopauseCard(controller: c, report: peri),
              const SizedBox(height: 12),
              _DoctorCard(controller: c),
              const SizedBox(height: 20),
              Text(
                'These are patterns in your own notes, not a diagnosis. '
                'CozyMoon is a wellness companion, not a medical service. '
                'Everything here is worked out on your phone. If something '
                'worries you, please talk to a doctor.',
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

class _PatternsCard extends StatelessWidget {
  const _PatternsCard({required this.controller, required this.patterns});
  final CycleController controller;
  final List<PatternInsight> patterns;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final f = controller.forecast;
    return Card(
      key: const Key('patterns-card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('🔮 Your cycle patterns', style: t.titleMedium),
          const SizedBox(height: 8),
          if (patterns.isEmpty)
            const Text(
                'Log how you feel ("How I feel today") through a couple of '
                'cycles, and I\'ll spot things like "low mood tends to show up '
                'about 3 days before your period".')
          else
            for (final p in patterns) ...[
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.thing.emoji, style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.message,
                            key: Key('pattern-${p.thing.id}'),
                            style: t.bodyLarge),
                        Text(
                          '${p.phase.emoji} ${p.phase.label} · ${p.evidence}',
                          style: t.bodySmall,
                        ),
                        if (_next(p, f.nextStart, f.lastStart) case final d?)
                          Text('Next likely around ${shortDate(d)}',
                              style: t.labelMedium),
                      ]),
                ),
              ]),
              const SizedBox(height: 12),
            ],
        ]),
      ),
    );
  }

  DateTime? _next(PatternInsight p, DateTime? next, DateTime? last) {
    final d = p.nextExpected(next, last);
    if (d == null || d.isBefore(controller.today)) return null;
    return d;
  }
}

enum TrendMetric { symptomDays, lowMood, hotFlashes, poorSleep, bleeding, pain }

extension on TrendMetric {
  String get label => switch (this) {
        TrendMetric.symptomDays => 'Symptom days',
        TrendMetric.lowMood => 'Low mood',
        TrendMetric.hotFlashes => 'Hot flashes',
        TrendMetric.poorSleep => 'Poor sleep',
        TrendMetric.bleeding => 'Bleeding days',
        TrendMetric.pain => 'Average pain',
      };

  double value(MonthSummary m) => switch (this) {
        TrendMetric.symptomDays => m.symptomDays.toDouble(),
        TrendMetric.lowMood => m.lowMoodDays.toDouble(),
        TrendMetric.hotFlashes => m.hotFlashDays.toDouble(),
        TrendMetric.poorSleep => m.poorSleepDays.toDouble(),
        TrendMetric.bleeding => m.bleedingDays.toDouble(),
        TrendMetric.pain => m.averagePain ?? 0,
      };
}

const _monthNames = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// A month-by-month bar chart of what she logged.
class MonthlyTrendCard extends StatefulWidget {
  const MonthlyTrendCard({super.key, required this.months});
  final List<MonthSummary> months;

  @override
  State<MonthlyTrendCard> createState() => _MonthlyTrendCardState();
}

class _MonthlyTrendCardState extends State<MonthlyTrendCard> {
  TrendMetric metric = TrendMetric.symptomDays;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final months = widget.months;
    final values = [for (final m in months) metric.value(m)];
    final maxV = values.fold<double>(0, (a, b) => a > b ? a : b);
    final anyLogged = months.any((m) => m.loggedDays > 0);
    final latest = months.last;
    return Card(
      key: const Key('trend-card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('📈 Month by month', style: t.titleMedium),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final m in TrendMetric.values)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    key: Key('metric-${m.name}'),
                    label: Text(m.label),
                    selected: metric == m,
                    onSelected: (_) => setState(() => metric = m),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 12),
          if (!anyLogged)
            const Text('Nothing logged yet. Your months will fill in here.')
          else
            SizedBox(
              height: 120,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < months.length; i++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                                metric == TrendMetric.pain
                                    ? (months[i].averagePain == null
                                        ? '–'
                                        : values[i].toStringAsFixed(1))
                                    : values[i].round().toString(),
                                style: t.labelMedium),
                            const SizedBox(height: 4),
                            Container(
                              height:
                                  maxV == 0 ? 2 : 2 + 70 * (values[i] / maxV),
                              decoration: BoxDecoration(
                                color: i == months.length - 1
                                    ? CozyColors.terracotta
                                    : CozyColors.sage,
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(_monthNames[months[i].month.month - 1],
                                style: t.labelSmall),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          if (latest.topSymptoms.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
                'Most logged this month: '
                '${latest.topSymptoms.map((s) => '${symptomEmoji(s)} ${s.label}').join(', ')}',
                style: t.bodySmall),
          ],
        ]),
      ),
    );
  }
}

class _PerimenopauseCard extends StatelessWidget {
  const _PerimenopauseCard({required this.controller, required this.report});
  final CycleController controller;
  final PerimenopauseReport report;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final s = controller.settings;
    final on = s.lifeStage == LifeStage.perimenopause;
    final r = report;
    return Card(
      key: const Key('peri-card'),
      color: on ? CozyColors.amber.withValues(alpha: 0.12) : null,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SwitchListTile(
            key: const Key('peri-mode'),
            contentPadding: EdgeInsets.zero,
            title: Text('🌗 Perimenopause mode', style: t.titleMedium),
            subtitle: const Text(
                'Tracks cycle drift, skipped periods, hot flashes, sleep and '
                'mood, with gentle "what\'s normal" tips.'),
            value: on,
            onChanged: (v) => controller.updateSettings(s.copyWith(
                lifeStage: v ? LifeStage.perimenopause : LifeStage.notSure)),
          ),
          if (!on && r.worthMentioning && s.lifeStage != LifeStage.menopause)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                  '💛 Some of what you logged is common in perimenopause '
                  '(${r.sign.headline.toLowerCase()}). Turning this on just '
                  'adds a few extra insights, it doesn\'t label you.',
                  key: const Key('peri-suggest')),
            ),
          if (on) ...[
            const SizedBox(height: 4),
            Text(r.sign.headline, style: t.titleSmall),
            Text(r.sign.body),
            const SizedBox(height: 10),
            _Stat('📏', 'Cycle length', r.driftSummary),
            _Stat(
                '🗓️',
                'Skipped periods',
                r.skippedPeriods == 0
                    ? 'No gaps of 60+ days in the last year.'
                    : '${r.skippedPeriods} ${r.skippedPeriods == 1 ? 'gap' : 'gaps'} '
                        'of 60+ days in the last year'
                        '${(r.daysSinceLastPeriod ?? 0) >= 60 ? ', including right now (${r.daysSinceLastPeriod} days)' : ''}.'),
            for (final tr in r.trends)
              _Stat(tr.emoji, tr.label, tr.summary,
                  trailing: switch (tr.trend) {
                    Trend.up => '↑',
                    Trend.down => '↓',
                    Trend.steady => '→',
                    Trend.none => '',
                  }),
            const Divider(height: 24),
            Text('What\'s normal at this stage', style: t.titleSmall),
            const SizedBox(height: 4),
            for (final tip in r.tips)
              ExpansionTile(
                key: Key('tip-${tip.title}'),
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 12),
                expandedAlignment: Alignment.centerLeft,
                leading: Text(tip.emoji, style: const TextStyle(fontSize: 22)),
                title: Text(tip.title),
                children: [
                  Text(tip.body),
                  if (tip.checkIf != null) ...[
                    const SizedBox(height: 6),
                    Text('🩺 Worth a doctor visit if ${tip.checkIf}',
                        style: t.bodySmall),
                  ],
                ],
              ),
          ],
        ]),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.emoji, this.title, this.body, {this.trailing = ''});
  final String emoji;
  final String title;
  final String body;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(emoji, style: const TextStyle(fontSize: 18)),
        const SizedBox(width: 10),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: t.labelLarge),
            Text(body),
          ]),
        ),
        if (trailing.isNotEmpty) Text(trailing, style: t.titleMedium),
      ]),
    );
  }
}

class _DoctorCard extends StatelessWidget {
  const _DoctorCard({required this.controller});
  final CycleController controller;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final notes = controller.forecast.notes;
    return Card(
      key: const Key('doctor-card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('🩺 Getting ready for a doctor visit', style: t.titleMedium),
          const SizedBox(height: 6),
          Text(notes.isEmpty
              ? 'Nothing in your logs needs a check right now. If anything '
                  'feels off, trust yourself and book a visit anyway.'
              : 'A few things in your logs are worth mentioning: '
                  '${notes.map((n) => n.title.toLowerCase()).join(', ')}.'),
          const SizedBox(height: 6),
          Text(
              'Always see a doctor for soaking through a pad or tampon every '
              'hour or two, bleeding between periods or after sex, periods '
              'that last more than 8 days, or any bleeding after menopause.',
              style: t.bodySmall),
          const SizedBox(height: 10),
          FilledButton.tonalIcon(
            key: const Key('open-visit-summary'),
            onPressed: () => showVisitSummarySheet(context, controller),
            icon: const Icon(Icons.description_outlined),
            label: const Text('Make a doctor-visit summary'),
          ),
        ]),
      ),
    );
  }
}
