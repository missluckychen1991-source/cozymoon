import 'cycle_models.dart';
import 'forecast.dart';

String _d(DateTime d) => dayKey(d);

/// A short, readable summary she can show a doctor.
String doctorSummary(Forecast f, List<Period> periods, List<DayLog> logs,
    {required DateTime today}) {
  final b = StringBuffer()
    ..writeln('CozyMoon cycle summary (made ${_d(today)})')
    ..writeln('Self-tracked, not a medical record.')
    ..writeln();
  if (!f.hasData) {
    b.writeln('No periods logged yet.');
    return b.toString();
  }
  b
    ..writeln('Last period started: ${_d(f.lastStart!)}')
    ..writeln('Average cycle: ${f.averageCycle.toStringAsFixed(1)} days '
        '(from ${f.cyclesUsed} recent cycles, newest weighted most)')
    ..writeln('Recent cycle lengths: '
        '${f.cycleLengths.isEmpty ? 'not enough data' : f.cycleLengths.join(', ')}')
    ..writeln('Typical bleeding length: ${f.periodLength} days')
    ..writeln('Next period expected: ${_d(f.earliest!)} to ${_d(f.latest!)}');
  if (f.daysLate > 0) {
    b.writeln('Currently ${f.daysLate} days later than expected');
  }
  if (f.notes.isNotEmpty) {
    b
      ..writeln()
      ..writeln('Things worth discussing:');
    for (final n in f.notes) {
      b.writeln('- ${n.title}');
    }
  }

  final recent =
      periods.length > 6 ? periods.sublist(periods.length - 6) : periods;
  final byDate = {for (final l in logs) l.date: l};
  b
    ..writeln()
    ..writeln('Recent periods:');
  for (final p in recent.reversed) {
    var maxPain = 0;
    var heaviest = FlowLevel.none;
    for (var d = p.start; !d.isAfter(p.end); d = addDays(d, 1)) {
      final l = byDate[d];
      if (l == null) continue;
      if ((l.pain ?? 0) > maxPain) maxPain = l.pain!;
      if (l.flow.index > heaviest.index) heaviest = l.flow;
    }
    b.writeln('- ${_d(p.start)}: ${p.length} days, heaviest flow '
        '${heaviest.label.toLowerCase()}${maxPain > 0 ? ', worst pain $maxPain/10' : ''}');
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
    b
      ..writeln()
      ..writeln('Symptoms in the last 3 months (days logged):');
    for (final e in top.take(8)) {
      b.writeln('- ${e.key.label}: ${e.value}');
    }
  }
  return b.toString();
}

String _csvCell(String v) =>
    v.contains(RegExp(r'[",\n]')) ? '"${v.replaceAll('"', '""')}"' : v;

/// Every logged day as a spreadsheet-friendly CSV.
String logsToCsv(Iterable<DayLog> logs) {
  final rows = logs.toList()..sort((a, b) => a.date.compareTo(b.date));
  final b = StringBuffer('date,flow,pain,moods,symptoms,note\n');
  for (final l in rows) {
    b.writeln([
      l.key,
      l.flow.name,
      l.pain?.toString() ?? '',
      _csvCell(l.moods.map((m) => m.name).join(' ')),
      _csvCell(l.symptoms.map((s) => s.name).join(' ')),
      _csvCell(l.note ?? ''),
    ].join(','));
  }
  return b.toString();
}
