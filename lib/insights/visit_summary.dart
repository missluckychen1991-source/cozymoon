import '../cycle/cycle_models.dart';
import '../cycle/forecast.dart';
import 'patterns.dart';
import 'perimenopause.dart';

/// A doctor-visit summary she can share as text or as a PDF.
///
/// Plain ASCII on purpose, so it reads the same in any email app and in
/// the PDF's built-in font. Nothing is sent anywhere unless she shares it.

class SummarySection {
  const SummarySection(this.heading, this.lines);
  final String heading;
  final List<String> lines;
}

class VisitSummary {
  const VisitSummary(
      {required this.title, required this.subtitle, required this.sections});
  final String title;
  final String subtitle;
  final List<SummarySection> sections;

  static const disclaimer =
      'Self-tracked notes made with the CozyMoon app. Not a medical record '
      'and not a diagnosis.';

  String toText() {
    final b = StringBuffer()
      ..writeln(title)
      ..writeln(subtitle)
      ..writeln(disclaimer);
    for (final s in sections) {
      b
        ..writeln()
        ..writeln(s.heading.toUpperCase());
      for (final l in s.lines) {
        b.writeln('- $l');
      }
    }
    return b.toString();
  }
}

String _d(DateTime d) => dayKey(d);

/// A question she could ask about each kind of note.
String questionFor(NoteKind kind) => switch (kind) {
      NoteKind.hardDay =>
        'I have had a day of severe pain or very heavy bleeding. What could '
            'cause it, and when should I get urgent care?',
      NoteKind.painBetween =>
        'I get strong pain outside my period. What could be causing it?',
      NoteKind.postMenopausalBleeding =>
        'I have had bleeding after my periods stopped. What tests do I need?',
      NoteKind.noPeriod90 =>
        'I have not had a period for 3+ months. What could be causing it?',
      NoteKind.irregular =>
        'My cycles have become irregular. Could this be perimenopause, '
            'thyroid or something else?',
      NoteKind.frequent =>
        'My periods are coming less than 24 days apart. Is that okay?',
      NoteKind.longGaps =>
        'My cycles are often longer than 38 days. Should we look into it?',
      NoteKind.longPeriod =>
        'My periods sometimes last more than 8 days. Should I be checked?',
      NoteKind.heavyFlow =>
        'My flow is very heavy. Could you check my iron and talk me through '
            'treatment options?',
      NoteKind.severePain =>
        'My period pain is often 7/10 or worse. Could it be endometriosis, '
            'adenomyosis or fibroids?',
      NoteKind.spotting ||
      NoteKind.bleedingBetween =>
        'I have bleeding or spotting between periods. What could cause it?',
    };

VisitSummary buildVisitSummary({
  required Forecast forecast,
  required List<Period> periods,
  required List<DayLog> logs,
  required LifeStage lifeStage,
  required DateTime today,
}) {
  final sections = <SummarySection>[];
  final f = forecast;

  sections.add(SummarySection('Cycle overview', [
    'Life stage (self-reported): ${lifeStage.label}',
    if (!f.hasData) 'No periods logged yet.',
    if (f.hasData) ...[
      'Last period started: ${_d(f.lastStart!)}',
      if (f.cyclesUsed > 0)
        'Average cycle: ${f.averageCycle.toStringAsFixed(1)} days '
            '(from ${f.cyclesUsed} recent cycles)',
      'Recent cycle lengths: '
          '${f.cycleLengths.isEmpty ? 'not enough data yet' : f.cycleLengths.join(', ')} days',
      'Typical bleeding length: ${f.periodLength} days',
      'Next period expected: ${_d(f.earliest!)} to ${_d(f.latest!)}',
      if (f.daysLate > 0) 'Currently ${f.daysLate} days later than expected',
    ],
  ]));

  if (f.notes.isNotEmpty) {
    sections.add(SummarySection('Things worth discussing', [
      for (final n in f.notes) '${n.title}${n.urgent ? ' (soon)' : ''}',
    ]));
  }

  final recentPeriods =
      periods.length > 6 ? periods.sublist(periods.length - 6) : periods;
  if (recentPeriods.isNotEmpty) {
    final byDate = {for (final l in logs) l.date: l};
    sections.add(SummarySection('Recent periods (newest first)', [
      for (final p in recentPeriods.reversed)
        () {
          final maxPain = worstPain(p, byDate);
          var heaviest = FlowLevel.none;
          var veryHeavyDays = 0;
          for (var d = p.start; !d.isAfter(p.end); d = addDays(d, 1)) {
            final l = byDate[d];
            if (l == null) continue;
            if (l.flow.index > heaviest.index) heaviest = l.flow;
            if (l.flow == FlowLevel.veryHeavy) veryHeavyDays++;
          }
          return '${_d(p.start)}: ${p.length} days, heaviest flow '
              '${heaviest.label.toLowerCase()}'
              '${veryHeavyDays > 0 ? ' ($veryHeavyDays very heavy days)' : ''}'
              '${maxPain > 0 ? ', worst pain $maxPain/10' : ''}';
        }(),
    ]));
  }

  final peri = PerimenopauseReport.from(logs, periods, today: today);
  if (lifeStage == LifeStage.perimenopause || peri.worthMentioning) {
    sections.add(SummarySection('Perimenopause signs', [
      peri.driftSummary.replaceAll('→', 'to'),
      'Cycle length changed by 7+ days ${peri.bigSwings} times recently',
      'Gaps of 60+ days in the last year: ${peri.skippedPeriods}',
      for (final t in peri.trends)
        if (t.trend != Trend.none) '${t.label}: ${t.summary}',
    ]));
  }

  final patterns = findPatterns(logs, periods, today: today, max: 5);
  if (patterns.isNotEmpty) {
    sections.add(SummarySection('Patterns noticed in my logs', [
      for (final p in patterns) '${p.message} ${p.evidence}',
    ]));
  }

  final counts = <Symptom, int>{};
  final since = addDays(today, -90);
  for (final l in logs.where((l) => !l.date.isBefore(since))) {
    for (final s in l.symptoms) {
      counts[s] = (counts[s] ?? 0) + 1;
    }
  }
  if (counts.isNotEmpty) {
    final top = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    sections.add(SummarySection('Symptoms in the last 3 months', [
      for (final e in top.take(8)) '${e.key.label}: ${e.value} days',
    ]));
  }

  final questions = <String>{
    for (final n in f.notes) questionFor(n.kind),
    if (lifeStage == LifeStage.perimenopause || peri.worthMentioning)
      'Which treatments for perimenopause symptoms would suit me?',
  };
  if (questions.isNotEmpty) {
    sections.add(
        SummarySection('Questions I would like to ask', questions.toList()));
  }

  return VisitSummary(
    title: 'My cycle summary for a doctor visit',
    subtitle: 'Made on ${_d(today)}',
    sections: sections,
  );
}
