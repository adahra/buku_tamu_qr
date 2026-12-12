import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:hadir/domain/models/guest.dart';

/// Builds a complete A4 PDF report: summary, hourly timeline, instansi breakdown, guest list.
Future<Uint8List> buildFinalReportPdf({
  required String eventName,
  required String eventDate,
  required String eventLocation,
  required ({
    int total,
    int hadir,
    int tidak,
    double rate,
    int? peakHour,
    int todayCount,
    int thisWeekCount,
    int uniqueInstansiCount,
  })
  stats,
  required Map<String, ({int total, int hadir, int tidak, double rate})>
  instansiStats,
  required Map<int, int> hourlyCounts,
  required List<GuestModel> guests,
}) async {
  final pdf = pw.Document();
  final dateFormat = DateFormat('yyyy-MM-dd HH:mm');
  final nowStr = DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now());

  final instansiEntries = instansiStats.entries.toList()
    ..sort((a, b) => b.value.total.compareTo(a.value.total));
  final hourKeys = hourlyCounts.keys.toList()..sort();

  pw.Widget sectionTitle(String text) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 12, bottom: 6),
    child: pw.Text(
      text,
      style: const pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
    ),
  );

  pdf.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      footer: (ctx) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          'Halaman ${ctx.pageNumber}/${ctx.pagesCount} • Dibuat $nowStr',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
        ),
      ),
      build: (context) => [
        pw.Text(
          'Laporan Kehadiran',
          style: const pw.TextStyle(
            fontSize: 22,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 4),
        pw.Text(eventName, style: const pw.TextStyle(fontSize: 14)),
        if (eventDate.trim().isNotEmpty)
          pw.Text(
            'Tanggal: $eventDate',
            style: const pw.TextStyle(fontSize: 10),
          ),
        if (eventLocation.trim().isNotEmpty)
          pw.Text(
            'Lokasi/Catatan: $eventLocation',
            style: const pw.TextStyle(fontSize: 10),
          ),
        pw.Divider(),

        sectionTitle('Ringkasan'),
        pw.TableHelper.fromTextArray(
          context: context,
          headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
          headerStyle: const pw.TextStyle(
            fontWeight: pw.FontWeight.bold,
            fontSize: 10,
          ),
          cellStyle: const pw.TextStyle(fontSize: 10),
          data: [
            ['Metrik', 'Nilai'],
            ['Total tamu terdaftar', '${stats.total}'],
            ['Hadir', '${stats.hadir}'],
            ['Tidak hadir', '${stats.tidak}'],
            ['Rate kehadiran', '${stats.rate.toStringAsFixed(1)}%'],
            ['Instansi unik', '${stats.uniqueInstansiCount}'],
            if (stats.peakHour != null)
              [
                'Jam puncak kedatangan',
                '${stats.peakHour.toString().padLeft(2, '0')}:00',
              ],
          ],
        ),

        if (hourKeys.isNotEmpty) ...[
          sectionTitle('Timeline Kedatangan per Jam'),
          pw.TableHelper.fromTextArray(
            context: context,
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
            headerStyle: const pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 10,
            ),
            cellStyle: const pw.TextStyle(fontSize: 10),
            data: [
              ['Jam', 'Jumlah Scan'],
              ...hourKeys.map(
                (h) => [
                  '${h.toString().padLeft(2, '0')}:00',
                  '${hourlyCounts[h]}',
                ],
              ),
              ['Total', '${hourlyCounts.values.fold<int>(0, (a, b) => a + b)}'],
            ],
          ),
        ],

        if (instansiEntries.isNotEmpty) ...[
          sectionTitle('Kehadiran per Instansi'),
          pw.TableHelper.fromTextArray(
            context: context,
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
            headerStyle: const pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 9,
            ),
            cellStyle: const pw.TextStyle(fontSize: 9),
            columnWidths: {
              0: const pw.FlexColumnWidth(3),
              1: const pw.FlexColumnWidth(1),
              2: const pw.FlexColumnWidth(1),
              3: const pw.FlexColumnWidth(1),
              4: const pw.FlexColumnWidth(1.2),
            },
            data: [
              ['Instansi', 'Total', 'Hadir', 'Tidak', 'Rate'],
              ...instansiEntries.map(
                (e) => [
                  e.key,
                  '${e.value.total}',
                  '${e.value.hadir}',
                  '${e.value.tidak}',
                  '${e.value.rate.toStringAsFixed(1)}%',
                ],
              ),
            ],
          ),
        ],

        sectionTitle('Daftar Tamu (${guests.length})'),
        pw.TableHelper.fromTextArray(
          context: context,
          headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
          headerStyle: const pw.TextStyle(
            fontWeight: pw.FontWeight.bold,
            fontSize: 8,
          ),
          cellStyle: const pw.TextStyle(fontSize: 8),
          columnWidths: {
            0: const pw.FlexColumnWidth(0.6),
            1: const pw.FlexColumnWidth(2.2),
            2: const pw.FlexColumnWidth(2),
            3: const pw.FlexColumnWidth(1),
            4: const pw.FlexColumnWidth(1.8),
          },
          data: [
            ['ID', 'Nama', 'Instansi', 'Meja', 'Waktu Scan'],
            ...guests.map(
              (g) => [
                '${g.id}',
                g.nama,
                g.instansi ?? '-',
                g.noMeja ?? '-',
                dateFormat.format(g.scannedAt),
              ],
            ),
          ],
        ),
      ],
    ),
  );

  return pdf.save();
}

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
