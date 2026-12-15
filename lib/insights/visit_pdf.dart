import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'visit_summary.dart';

/// Lays the visit summary out as a one or two page A4 PDF.
Future<Uint8List> visitSummaryPdf(VisitSummary s) {
  final doc = pw.Document(title: s.title, author: 'CozyMoon');
  const accent = PdfColor.fromInt(0xFFD97757);
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(40),
    build: (context) => [
      pw.Text(s.title,
          style: pw.TextStyle(
              fontSize: 20, fontWeight: pw.FontWeight.bold, color: accent)),
      pw.SizedBox(height: 4),
      pw.Text(s.subtitle, style: const pw.TextStyle(fontSize: 11)),
      pw.SizedBox(height: 4),
      pw.Text(VisitSummary.disclaimer,
          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
      for (final section in s.sections) ...[
        pw.SizedBox(height: 14),
        pw.Text(section.heading,
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
        pw.Divider(color: accent, thickness: 0.6),
        for (final line in section.lines)
          pw.Bullet(text: line, style: const pw.TextStyle(fontSize: 11)),
      ],
    ],
  ));
  return doc.save();
}
