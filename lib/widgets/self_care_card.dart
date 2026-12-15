import 'package:flutter/material.dart';

import '../cycle/cycle_models.dart';
import '../cycle/cycle_store.dart';
import '../insights/phase_map.dart';
import '../insights/self_care.dart';
import '../models/cycle.dart' show Phase;

Phase? phaseToday(CycleController c) {
  final f = c.forecast;
  return currentPhase(
      cycleDay: f.cycleDay, cycleLength: f.roundedCycle, onPeriod: f.onPeriod);
}

int _daySeed(DateTime d) => daysBetween(DateTime(d.year), d);

/// Cozy ideas for where she is in her cycle today.
class SelfCareCard extends StatelessWidget {
  const SelfCareCard({
    super.key,
    required this.controller,
    required this.onOpenNook,
    this.count = 3,
    this.onMore,
  });

  final CycleController controller;
  final VoidCallback onOpenNook;
  final int count;

  /// Shows a "More ideas and my patterns" link when set.
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final phase = phaseToday(controller);
    final ideas = selfCareFor(
      phase,
      perimenopause: controller.settings.lifeStage == LifeStage.perimenopause,
      seed: _daySeed(controller.today),
      count: count,
    );
    return Card(
      key: const Key('self-care-card'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${phase?.emoji ?? '🫖'} ${phaseCareHeadline(phase)}',
              style: t.titleMedium),
          const SizedBox(height: 4),
          for (final idea in ideas)
            ListTile(
              key: Key('care-${idea.id}'),
              contentPadding: EdgeInsets.zero,
              leading: Text(idea.emoji, style: const TextStyle(fontSize: 24)),
              title: Text(idea.title),
              subtitle: Text(idea.body),
              trailing: idea.action == SelfCareAction.calmVideos
                  ? const Icon(Icons.chevron_right)
                  : null,
              onTap:
                  idea.action == SelfCareAction.calmVideos ? onOpenNook : null,
            ),
          if (onMore != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: const Key('open-insights'),
                onPressed: onMore,
                child: const Text('More ideas and my patterns →'),
              ),
            ),
        ]),
      ),
    );
  }
}
