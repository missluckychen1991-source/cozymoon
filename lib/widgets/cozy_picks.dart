import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../content/picks.dart';

/// A small, disclosed row of comfort picks. Hidden until a tag is set.
class CozyPicksCard extends StatelessWidget {
  const CozyPicksCard({super.key, this.picks = cozyPicks});
  final List<CozyPick> picks;

  @override
  Widget build(BuildContext context) {
    if (amazonAssociatesTag.isEmpty) return const SizedBox.shrink();
    final t = Theme.of(context).textTheme;
    return Card(
      key: const Key('cozy-picks'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('🛍️ Cozy picks', style: t.titleSmall),
            const SizedBox(height: 8),
            for (final p in picks)
              ListTile(
                key: Key('pick-${p.search}'),
                contentPadding: EdgeInsets.zero,
                leading: Text(p.emoji, style: const TextStyle(fontSize: 22)),
                title: Text(p.title),
                trailing: const Icon(Icons.open_in_new, size: 18),
                onTap: () {
                  final url = p.url;
                  if (url != null) {
                    launchUrl(url, mode: LaunchMode.externalApplication);
                  }
                },
              ),
            const SizedBox(height: 4),
            Text(affiliateDisclosure, style: t.bodySmall),
          ],
        ),
      ),
    );
  }
}
