import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Builds an A4 PDF document with per-instansi attendance statistics.
Future<Uint8List> buildStatsPdf(
  Map<String, ({int total, int hadir, int tidak, double rate})> instansiStats,
) async {
  final pdf = pw.Document();

  final entries = instansiStats.entries.toList()
    ..sort((a, b) => b.value.total.compareTo(a.value.total));

  pdf.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(24),
      build: (context) {
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'Statistik Kehadiran per Instansi',
              style: const pw.TextStyle(
                fontSize: 20,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 16),
            pw.TableHelper.fromTextArray(
              context: context,
              data: [
                ['Instansi', 'Total', 'Hadir', 'Tidak', 'Rate (%)'],
                ...entries.map(
                  (e) => [
                    e.key,
                    e.value.total.toString(),
                    e.value.hadir.toString(),
                    e.value.tidak.toString(),
                    e.value.rate.toStringAsFixed(1),
                  ],
                ),
              ],
              columnWidths: {
                0: const pw.FractionColumnWidth(0.35),
                1: const pw.FractionColumnWidth(0.15),
                2: const pw.FractionColumnWidth(0.15),
                3: const pw.FractionColumnWidth(0.15),
                4: const pw.FractionColumnWidth(0.20),
              },
              headerStyle: const pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 10,
              ),
              cellStyle: const pw.TextStyle(fontSize: 10),
              headerDecoration: const pw.BoxDecoration(
                color: PdfColors.grey300,
              ),
            ),
          ],
        );
      },
    ),
  );

  return pdf.save();
}
