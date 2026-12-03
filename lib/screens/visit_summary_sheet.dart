import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';

import '../cycle/cycle_store.dart';
import '../insights/visit_pdf.dart';
import '../insights/visit_summary.dart';

VisitSummary visitSummaryFor(CycleController c) => buildVisitSummary(
      forecast: c.forecast,
      periods: c.periods,
      logs: c.logs.values.toList(),
      lifeStage: c.settings.lifeStage,
      today: c.today,
    );

/// Lets her preview, copy or share a summary for her doctor.
/// Nothing leaves the phone unless she shares it herself.
Future<void> showVisitSummarySheet(
    BuildContext context, CycleController controller) {
  final summary = visitSummaryFor(controller);
  final text = summary.toText();
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) {
      final t = Theme.of(context).textTheme;
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        maxChildSize: 0.95,
        builder: (context, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Text('Doctor-visit summary 🩺', style: t.titleLarge),
            const SizedBox(height: 6),
            const Text(
                'A short, plain summary of what you logged, plus questions you '
                'might want to ask. Bring it to your appointment or send it to '
                'your clinic. Nothing is sent unless you share it.'),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const Key('share-visit-pdf'),
              onPressed: () async {
                final bytes = await visitSummaryPdf(summary);
                await Printing.sharePdf(
                    bytes: bytes, filename: 'cozymoon-visit-summary.pdf');
              },
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('Share as PDF'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('copy-visit-text'),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: text));
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Summary copied')));
              },
              icon: const Icon(Icons.copy_outlined),
              label: const Text('Copy as text'),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(summary.title, style: t.titleMedium),
                    Text(summary.subtitle, style: t.bodySmall),
                    for (final s in summary.sections) ...[
                      const SizedBox(height: 12),
                      Text(s.heading, style: t.titleSmall),
                      for (final l in s.lines)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text('• $l'),
                        ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(VisitSummary.disclaimer, style: t.bodySmall),
          ],
        ),
      );
    },
  );
}
