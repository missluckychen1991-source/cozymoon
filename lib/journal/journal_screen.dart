import 'package:flutter/material.dart';

import '../cycle/cycle_models.dart' show addDays, daysBetween;
import 'journal_models.dart';
import 'journal_store.dart';
import 'streaks.dart';

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String journalDate(DateTime d, DateTime today) {
  final diff = daysBetween(d, today);
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  return '${_weekdays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}';
}

/// The mood-and-body journal with its gentle streak.
class JournalScreen extends StatelessWidget {
  const JournalScreen({super.key, required this.journal});
  final JournalController journal;

  Future<void> _write(BuildContext context, DateTime day) async {
    final note = await Navigator.of(context).push<String>(MaterialPageRoute(
        builder: (_) => JournalEntryPage(journal: journal, day: day)));
    if (note != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(note)));
    }
  }

  void _settings(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (_) => JournalSettingsSheet(journal: journal),
      );

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mood & body journal'),
        actions: [
          IconButton(
            key: const Key('journal-settings'),
            tooltip: 'Journal settings',
            onPressed: () => _settings(context),
            icon: const Icon(Icons.tune),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: journal,
        builder: (context, _) {
          final today = journal.today;
          final todayEntry = journal.entryFor(today);
          final entries = journal.entries;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              if (journal.settings.showStreaks) ...[
                StreakCard(streak: journal.streak),
                const SizedBox(height: 16),
              ],
              FilledButton.icon(
                key: const Key('journal-write'),
                onPressed: () => _write(context, today),
                icon: Icon(
                    todayEntry == null ? Icons.edit_note : Icons.edit_outlined),
                label: Text(todayEntry == null
                    ? 'How are you, really? Write today\'s page'
                    : 'Add to today\'s page'),
              ),
              const SizedBox(height: 24),
              if (entries.isEmpty)
                Text(
                  'Each page takes about a minute: your inner weather, your '
                  'energy, how your body feels and one small good thing. '
                  'Skip anything you like.',
                  style: t.bodyMedium,
                )
              else ...[
                Text('Your pages', style: t.titleMedium),
                const SizedBox(height: 8),
                for (final e in entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _EntryCard(
                      entry: e,
                      today: today,
                      onTap: () => _write(context, e.date),
                    ),
                  ),
              ],
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: addDays(today, -1),
                    firstDate: addDays(today, -365),
                    lastDate: today,
                    helpText: 'Write a page for',
                  );
                  if (picked != null && context.mounted) {
                    await _write(context, picked);
                  }
                },
                icon: const Icon(Icons.history),
                label: const Text('Write for an earlier day'),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Seven candles for the week. Lit where she wrote; the rest simply wait.
class StreakCard extends StatelessWidget {
  const StreakCard({super.key, required this.streak});
  final CozyStreak streak;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final badges = earnedBadges(streak.total);
    final next = nextBadge(streak.total);
    return Card(
      key: const Key('streak-card'),
      color: scheme.tertiary.withValues(alpha: 0.15),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(gentleNote(streak),
              key: const Key('streak-note'), style: t.titleMedium),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final lit in streak.week)
                Opacity(
                  opacity: lit ? 1 : 0.35,
                  child: Text(lit ? '🕯️' : '🌙',
                      style: const TextStyle(fontSize: 24)),
                ),
            ],
          ),
          if (streak.total > 0) ...[
            const SizedBox(height: 14),
            Text(
              badges.isEmpty
                  ? ''
                  : 'Your garden: ${badges.map((b) => b.emoji).join(' ')}',
              style: t.bodyLarge,
            ),
            if (next != null)
              Text(
                  '${next.pages - streak.total} more '
                  '${next.pages - streak.total == 1 ? 'page' : 'pages'} '
                  'until ${next.emoji} ${next.name}, whenever you\'re ready.',
                  style: t.bodySmall),
          ],
        ]),
      ),
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard(
      {required this.entry, required this.today, required this.onTap});
  final JournalEntry entry;
  final DateTime today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final bits = [
      if (entry.weather != null)
        '${entry.weather!.emoji} ${entry.weather!.label}',
      if (entry.energy != null) energyEmoji[entry.energy! - 1],
      ...entry.body.map((b) => b.label),
    ];
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(journalDate(entry.date, today), style: t.titleSmall),
            if (bits.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(bits.join(' · '), style: t.bodyMedium),
            ],
            if (entry.goodThing.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('🌷 ${entry.goodThing}', style: t.bodyMedium),
            ],
            if (entry.note.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(entry.note,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: t.bodySmall),
            ],
          ]),
        ),
      ),
    );
  }
}

/// Write or edit one day's page. Pops with a gentle note when saved.
class JournalEntryPage extends StatefulWidget {
  const JournalEntryPage({super.key, required this.journal, required this.day});
  final JournalController journal;
  final DateTime day;

  @override
  State<JournalEntryPage> createState() => _JournalEntryPageState();
}

class _JournalEntryPageState extends State<JournalEntryPage> {
  late final _existing = widget.journal.entryFor(widget.day);
  late JournalEntry _entry = _existing ?? JournalEntry(date: widget.day);
  late final _good = TextEditingController(text: _entry.goodThing);
  late final _note = TextEditingController(text: _entry.note);

  @override
  void dispose() {
    _good.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final entry =
        _entry.copyWith(goodThing: _good.text.trim(), note: _note.text.trim());
    await widget.journal.save(entry);
    if (!mounted) return;
    final s = widget.journal.streak;
    Navigator.of(context).pop(entry.isEmpty
        ? null
        : widget.journal.settings.showStreaks
            ? savedNote(s)
            : 'Saved. 🌙');
  }

  Future<void> _delete() async {
    await widget.journal.delete(widget.day);
    if (mounted) Navigator.of(context).pop('Page removed.');
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    Widget heading(String text) => Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 8),
          child: Text(text, style: t.titleSmall),
        );
    return Scaffold(
      appBar: AppBar(
        title: Text(journalDate(widget.day, widget.journal.today)),
        actions: [
          if (_existing != null)
            IconButton(
              tooltip: 'Remove this page',
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
        children: [
          Text('Everything is optional. Fill in only what feels right.',
              style: t.bodyMedium),
          heading('Inner weather'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final w in InnerWeather.values)
              ChoiceChip(
                key: Key('weather-${w.name}'),
                label: Text('${w.emoji} ${w.label}'),
                selected: _entry.weather == w,
                onSelected: (on) => setState(() => _entry = on
                    ? _entry.copyWith(weather: w)
                    : _entry.copyWith(clearWeather: true)),
              ),
          ]),
          heading('Energy'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (var i = 1; i <= 5; i++)
              ChoiceChip(
                key: Key('energy-$i'),
                label: Text('${energyEmoji[i - 1]} ${energyLabels[i - 1]}'),
                selected: _entry.energy == i,
                onSelected: (on) => setState(() => _entry = on
                    ? _entry.copyWith(energy: i)
                    : _entry.copyWith(clearEnergy: true)),
              ),
          ]),
          heading('How your body feels'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final b in BodyFeel.values)
              FilterChip(
                key: Key('body-${b.name}'),
                label: Text(b.label),
                selected: _entry.body.contains(b),
                onSelected: (on) => setState(() => _entry = _entry.copyWith(
                    body: on
                        ? {..._entry.body, b}
                        : ({..._entry.body}..remove(b)))),
              ),
          ]),
          heading('One small good thing'),
          TextField(
            key: const Key('journal-good'),
            controller: _good,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
                hintText: 'A warm drink, a text from a friend, a nap…'),
          ),
          heading('Anything else on your mind'),
          TextField(
            key: const Key('journal-note'),
            controller: _note,
            minLines: 3,
            maxLines: 8,
            textCapitalization: TextCapitalization.sentences,
            decoration:
                const InputDecoration(hintText: 'Just for you. Private.'),
          ),
          const SizedBox(height: 24),
          FilledButton(
            key: const Key('journal-save'),
            onPressed: _save,
            child: const Text('Save this page'),
          ),
        ],
      ),
    );
  }
}

/// Streaks on or off, and how many rest days are built in.
class JournalSettingsSheet extends StatelessWidget {
  const JournalSettingsSheet({super.key, required this.journal});
  final JournalController journal;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: journal,
      builder: (context, _) {
        final s = journal.settings;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  key: const Key('streaks-switch'),
                  contentPadding: EdgeInsets.zero,
                  value: s.showStreaks,
                  onChanged: (v) =>
                      journal.updateSettings(s.copyWith(showStreaks: v)),
                  title: const Text('Show cozy streaks'),
                  subtitle: const Text(
                      'Candles and garden badges. Turn off for a plain journal.'),
                ),
                if (s.showStreaks) ...[
                  const SizedBox(height: 8),
                  Text('Rest days built in', style: t.titleSmall),
                  const SizedBox(height: 4),
                  Text(
                      'How many days you can skip while your candle keeps '
                      'glowing.',
                      style: t.bodySmall),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, children: [
                    for (final d in const [1, 2, 3, 7])
                      ChoiceChip(
                        label: Text(d == 7 ? 'A whole week' : '$d'),
                        selected: s.restDays == d,
                        onSelected: (_) =>
                            journal.updateSettings(s.copyWith(restDays: d)),
                      ),
                  ]),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
