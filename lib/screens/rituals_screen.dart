import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../app_state.dart';
import '../rituals/ritual_controller.dart';
import '../rituals/rituals.dart';
import '../services/ambient_service.dart';

/// Today's small, kind habits. Nothing to win or lose, just ticks.
class RitualsScreen extends StatelessWidget {
  const RitualsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context).rituals;
    final t = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final (done, total) = c.summary;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Daily rituals 🕯️'),
            actions: [
              IconButton(
                key: const Key('ritual-settings'),
                tooltip: 'Choose rituals and reminders',
                icon: const Icon(Icons.tune),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const RitualSettingsScreen())),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              Text(
                total == 0
                    ? 'No rituals picked. Tap ⚙ to choose a few.'
                    : done == total
                        ? 'All done today. Look at you, looking after you 💛'
                        : '$done of $total today · any amount counts',
                key: const Key('rituals-progress'),
                style: t.titleMedium,
              ),
              const SizedBox(height: 10),
              if (total > 0)
                LinearProgressIndicator(
                    value: done / total,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(8)),
              const SizedBox(height: 16),
              for (final r in c.settings.shown)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _RitualTile(ritual: r, controller: c),
                ),
              const SizedBox(height: 8),
              Text('Gentle prompts for everyday wellbeing, not medical advice.',
                  style: t.bodySmall),
            ],
          ),
        );
      },
    );
  }
}

String _progressLabel(Ritual r, int value) {
  final n = stepsDone(r, value);
  return switch (r.kind) {
    RitualKind.water => '$n of ${r.goal} glasses',
    RitualKind.nutrients => '$n of ${r.goal} bites',
    RitualKind.windDown => '$n of ${r.goal} steps',
    _ => n >= r.goal ? 'Done today' : r.blurb,
  };
}

class _RitualTile extends StatelessWidget {
  const _RitualTile({required this.ritual, required this.controller});
  final Ritual ritual;
  final RitualController controller;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final value = controller.value(ritual.kind);
    final done = isDone(ritual, value);
    return Card(
      child: ListTile(
        key: Key('ritual-${ritual.kind.name}'),
        leading: CircleAvatar(
          backgroundColor:
              done ? scheme.secondary : scheme.primary.withValues(alpha: .15),
          child: done
              ? const Icon(Icons.check, color: Colors.white)
              : Text(ritual.emoji, style: const TextStyle(fontSize: 20)),
        ),
        title: Text(ritual.title),
        subtitle: Text(_progressLabel(ritual, value),
            maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: ritual.kind == RitualKind.water && !done
            ? IconButton(
                key: const Key('water-quick-add'),
                tooltip: 'Add a glass',
                icon: const Icon(Icons.add_circle_outline),
                onPressed: () => controller.addWater(1),
              )
            : const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => RitualDetailScreen(kind: ritual.kind))),
      ),
    );
  }
}

/// One ritual, opened from the list.
class RitualDetailScreen extends StatelessWidget {
  const RitualDetailScreen({super.key, required this.kind});
  final RitualKind kind;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = state.rituals;
    final r = ritualFor(kind);
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final value = c.value(kind);
        final done = isDone(r, value);
        final List<Widget> body = switch (kind) {
          RitualKind.water => [
              Text('${stepsDone(r, value)} of ${r.goal} glasses',
                  key: const Key('water-count'), style: t.headlineSmall),
              const SizedBox(height: 12),
              Wrap(spacing: 6, children: [
                for (var i = 0; i < r.goal; i++)
                  Icon(
                      i < value
                          ? Icons.local_drink
                          : Icons.local_drink_outlined,
                      size: 36,
                      color: i < value ? scheme.secondary : scheme.outline),
              ]),
              const SizedBox(height: 20),
              Row(children: [
                FilledButton.icon(
                  key: const Key('water-add'),
                  onPressed: () => c.addWater(1),
                  icon: const Icon(Icons.add),
                  label: const Text('A glass'),
                ),
                const SizedBox(width: 12),
                TextButton(
                  onPressed: value > 0 ? () => c.addWater(-1) : null,
                  child: const Text('Undo'),
                ),
              ]),
              if (value > r.goal) ...[
                const SizedBox(height: 12),
                Text('Extra glasses, nice. Thirsty days are real.',
                    style: t.bodyMedium),
              ],
              const SizedBox(height: 20),
              Text(
                  'Tea, milk, soup and watery fruit count too. If your doctor '
                  'has asked you to limit fluids, follow their advice.',
                  style: t.bodySmall),
            ],
          RitualKind.nutrients || RitualKind.windDown => [
              Text(r.blurb, style: t.bodyLarge),
              const SizedBox(height: 12),
              for (final (i, item) in r.checklist.indexed)
                Card(
                  child: CheckboxListTile(
                    key: Key('tick-${kind.name}-$i'),
                    value: isTicked(value, i),
                    onChanged: (_) => c.toggle(kind, i),
                    title: Text(item),
                  ),
                ),
              if (kind == RitualKind.windDown) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  key: const Key('wind-down-rain'),
                  onPressed: () => state.ambient.setVolume(Ambient.rain, 0.5),
                  icon: const Text('🌧️'),
                  label: const Text('Play soft rain'),
                ),
                const SizedBox(height: 12),
                Text(
                    'Keeping a steady wake-up time, even on weekends, helps '
                    'sleep more than almost anything else.',
                    style: t.bodySmall),
              ] else ...[
                const SizedBox(height: 12),
                Card(
                  color: scheme.tertiary.withValues(alpha: .2),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(nutrientNote,
                        key: const Key('nutrient-note'), style: t.bodyMedium),
                  ),
                ),
              ],
            ],
          RitualKind.stretch => () {
              final (name, steps) = stretchFor(DateTime.now());
              return [
                Text('Today: $name', style: t.titleLarge),
                const SizedBox(height: 12),
                for (final (i, s) in steps.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text('${i + 1}. $s', style: t.bodyLarge),
                  ),
                const SizedBox(height: 8),
                Text('Move gently and skip anything that hurts.',
                    style: t.bodySmall),
                const SizedBox(height: 20),
                FilledButton(
                  key: const Key('ritual-complete'),
                  onPressed: done ? null : () => c.complete(kind),
                  child: Text(done ? 'Done today 💪' : 'I did it 💪'),
                ),
              ];
            }(),
          RitualKind.breathe => [
              BreathingSession(onFinished: () => c.complete(kind)),
              if (done)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text('Done for today. Come back any time you need it.',
                      textAlign: TextAlign.center, style: t.bodyMedium),
                ),
            ],
        };

        return Scaffold(
          appBar: AppBar(title: Text('${r.emoji} ${r.title}')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: body,
          ),
        );
      },
    );
  }
}

/// A short guided breathing session: in for 4, out for 6.
class BreathingSession extends StatefulWidget {
  const BreathingSession({super.key, required this.onFinished});
  final VoidCallback onFinished;

  @override
  State<BreathingSession> createState() => _BreathingSessionState();
}

class _BreathingSessionState extends State<BreathingSession>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  int _minutes = 1;
  Duration _elapsed = Duration.zero;
  bool _running = false;
  bool _finished = false;

  Duration get _length => Duration(minutes: _minutes);

  void _tick(Duration elapsed) {
    if (elapsed >= _length) {
      _ticker.stop();
      setState(() {
        _elapsed = _length;
        _running = false;
        _finished = true;
      });
      widget.onFinished();
      return;
    }
    setState(() => _elapsed = elapsed);
  }

  void _start() {
    setState(() {
      _elapsed = Duration.zero;
      _running = true;
      _finished = false;
    });
    _ticker.start();
  }

  void _stop() {
    _ticker.stop();
    setState(() => _running = false);
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final phase = breathPhaseAt(_elapsed);
    // Grows on the in-breath, softens on the out-breath.
    final grow = _running
        ? (phase.inhale ? phase.progress : 1 - phase.progress)
        : (_finished ? 0.0 : 0.3);
    final left = _length - _elapsed;
    final secs = left.inSeconds;

    return Column(children: [
      if (!_running) ...[
        Text('How long?', style: t.titleMedium),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          for (final m in const [1, 3, 5])
            ChoiceChip(
              key: Key('breathe-$m'),
              label: Text('$m min'),
              selected: _minutes == m,
              onSelected: (_) => setState(() => _minutes = m),
            ),
        ]),
        const SizedBox(height: 16),
      ],
      SizedBox(
        height: 240,
        child: Center(
          child: Container(
            width: 110 + 120 * grow,
            height: 110 + 120 * grow,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: scheme.secondary.withValues(alpha: .25 + .35 * grow),
            ),
            alignment: Alignment.center,
            child: Text(
              _running
                  ? (phase.inhale ? 'Breathe in…' : 'And out…')
                  : (_finished ? 'Lovely 💛' : 'Ready'),
              key: const Key('breathe-cue'),
              style: t.titleMedium,
            ),
          ),
        ),
      ),
      if (_running)
        Text('${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')} left',
            style: t.bodyMedium),
      const SizedBox(height: 16),
      if (_running)
        OutlinedButton(
            key: const Key('breathe-stop'),
            onPressed: _stop,
            child: const Text('Stop for now'))
      else
        FilledButton(
            key: const Key('breathe-start'),
            onPressed: _start,
            child: Text(_finished ? 'Go again' : 'Start')),
      const SizedBox(height: 12),
      Text('If you feel light-headed, breathe normally and rest.',
          style: t.bodySmall),
    ]);
  }
}

/// Pick which rituals to show and which ones get a gentle reminder.
class RitualSettingsScreen extends StatelessWidget {
  const RitualSettingsScreen({super.key});

  Future<void> _set(BuildContext context, RitualController c, RitualKind k,
      RitualPref p) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await c.updatePref(k, p);
    if (!ok) {
      messenger.showSnackBar(const SnackBar(
          content: Text('Notifications are off for CozyMoon. You can turn '
              'them on in your phone settings.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context).rituals;
    final t = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('Your rituals')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 32),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                  'Pick the ones that feel good. Reminders are optional and '
                  'stay on your phone.',
                  style: t.bodyMedium),
            ),
            for (final r in rituals) ...[
              const Divider(height: 24),
              SwitchListTile(
                key: Key('show-${r.kind.name}'),
                title: Text('${r.emoji} ${r.title}'),
                subtitle: Text(r.blurb),
                value: c.settings[r.kind].shown,
                onChanged: (v) => _set(
                    context, c, r.kind, c.settings[r.kind].copyWith(shown: v)),
              ),
              if (c.settings[r.kind].shown)
                SwitchListTile(
                  key: Key('remind-${r.kind.name}'),
                  title: const Text('Remind me'),
                  value: c.settings[r.kind].remind,
                  onChanged: (v) => _set(context, c, r.kind,
                      c.settings[r.kind].copyWith(remind: v)),
                  secondary: TextButton(
                    key: Key('time-${r.kind.name}'),
                    onPressed: () async {
                      final p = c.settings[r.kind];
                      final picked = await showTimePicker(
                          context: context,
                          initialTime:
                              TimeOfDay(hour: p.hour, minute: p.minute));
                      if (picked != null && context.mounted) {
                        await _set(
                            context,
                            c,
                            r.kind,
                            p.copyWith(
                                hour: picked.hour, minute: picked.minute));
                      }
                    },
                    child: Text(TimeOfDay(
                            hour: c.settings[r.kind].hour,
                            minute: c.settings[r.kind].minute)
                        .format(context)),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
