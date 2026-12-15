import 'package:flutter/material.dart';

import '../app_state.dart';
import '../cycle/cycle_models.dart' show daysBetween;
import '../journal/journal_screen.dart';
import '../journal/streaks.dart';
import '../models/cycle.dart';
import '../models/profile.dart';
import '../widgets/companion.dart';
import 'chat_screen.dart';
import 'home_shell.dart';
import 'rituals_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static const starters = [
    'Annoyed at everyone today',
    'Worried about getting older',
    'Period cramps suck',
    'Share a small win',
  ];

  String _greeting(Profile p, CycleStatus c) {
    final name = p.displayName;
    final hour = DateTime.now().hour;
    final hello = hour < 12 ? 'Morning' : (hour < 18 ? 'Hey' : 'Evening');
    return switch (p.checkIn) {
      CheckIn.crampy =>
        '$hello $name. Heating pad on, expectations off. I\'m right here.',
      CheckIn.stressed =>
        '$hello $name. Brain-fog days are real. Let\'s go slow today.',
      CheckIn.prettyGood =>
        '$hello $name! Love that for you. What\'s making today good?',
      CheckIn.exploring => c.mode == Mode.cozyCocoon
          ? '$hello $name. Cocoon season. Be extra soft with yourself.'
          : '$hello $name! Pull up a chair, the tea is warm.',
    };
  }

  String _nextHint(AppState state) {
    final f = state.cycleTracker.forecast;
    if (!f.hasData) return 'Tap to start your period tracker →';
    if (f.onPeriod) return 'Tap to log how today feels →';
    if (f.daysLate > 0) return 'Running a little late · tap for details →';
    final days = daysBetween(state.cycleTracker.today, f.nextStart!);
    if (days <= 0) return 'Period could start any day · tap to log →';
    return 'Next period in about $days days · tap for your calendar →';
  }

  Future<void> _openChat(BuildContext context, [String? starter]) async {
    final shell = context.findAncestorStateOfType<HomeShellState>();
    final tab = await Navigator.of(context).push<int>(
        MaterialPageRoute(builder: (_) => ChatScreen(starter: starter)));
    if (tab != null) shell?.goTo(tab);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = state.profile;
    final c = state.cycle;
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('CozyMoon'),
        actions: [
          IconButton(
            tooltip: state.nightMode ? 'Warm Tea theme' : 'Cozy Dark theme',
            onPressed: state.toggleNight,
            icon: Icon(state.nightMode
                ? Icons.wb_sunny_outlined
                : Icons.nightlight_outlined),
          ),
          IconButton(
            tooltip: 'Settings',
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SettingsScreen())),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(children: [
                const Companion(size: 84),
                const SizedBox(width: 16),
                Expanded(child: Text(_greeting(p, c), style: t.titleMedium)),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            color: scheme.primary.withValues(alpha: 0.1),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: const Key('open-cycle'),
              onTap: () =>
                  context.findAncestorStateOfType<HomeShellState>()?.goTo(1),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          c.day == null
                              ? '${c.mode.emoji} ${c.mode.label}'
                              : 'Day ${c.day} · ${c.mode.emoji} ${c.mode.label}',
                          key: const Key('phase'),
                          style: t.titleLarge),
                      const SizedBox(height: 6),
                      Text(c.mode.blurb, style: t.bodyMedium),
                      const SizedBox(height: 6),
                      Text(_nextHint(state), style: t.labelLarge),
                    ]),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text('How are you feeling?', style: t.titleMedium),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final m in CheckIn.values)
              ChoiceChip(
                label: Text('${m.emoji} ${m.label}'),
                selected: p.checkIn == m,
                onSelected: (_) => state.update(p.copyWith(checkIn: m)),
              ),
          ]),
          const SizedBox(height: 24),
          FilledButton.icon(
            key: const Key('open-chat'),
            onPressed: () => _openChat(context),
            icon: const Icon(Icons.chat_bubble_outline),
            label: const Text('Confide or Ask Me Anything'),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final s in starters)
              ActionChip(
                  label: Text(s), onPressed: () => _openChat(context, s)),
          ]),
          const SizedBox(height: 20),
          Builder(builder: (context) {
            final (done, total) = state.rituals.summary;
            return Card(
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                key: const Key('open-rituals'),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                leading: const Text('🕯️', style: TextStyle(fontSize: 26)),
                title: const Text("Today's little rituals"),
                subtitle: Text(total == 0
                    ? 'Water, stretching, breathing and a cosy wind-down'
                    : done == total
                        ? 'All $total done. So proud of you 💛'
                        : '$done of $total done today'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const RitualsScreen())),
              ),
            );
          }),
          const SizedBox(height: 12),
          _JournalCard(state: state),
        ],
      ),
    );
  }
}

/// A doorway to the mood-and-body journal, with its gentle streak.
class _JournalCard extends StatelessWidget {
  const _JournalCard({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final journal = state.journal;
    final streak = journal.streak;
    final subtitle = journal.settings.showStreaks
        ? gentleNote(streak)
        : (streak.todayDone
            ? 'Today\'s page is written. Tap to add more.'
            : 'A minute for your mood and body, whenever you like.');
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const Key('open-journal'),
        onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => JournalScreen(journal: journal))),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(children: [
            Text(
                journal.settings.showStreaks && streak.current > 0
                    ? '🕯️'
                    : '📓',
                style: const TextStyle(fontSize: 32)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Mood & body journal', style: t.titleMedium),
                    const SizedBox(height: 4),
                    Text(subtitle, style: t.bodyMedium),
                  ]),
            ),
          ]),
        ),
      ),
    );
  }
}
