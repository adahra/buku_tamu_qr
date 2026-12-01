import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:registrasi_tamu/domain/models/qr_payload.dart';

/// Builds an A4 PDF document containing QR codes for all [payloads],
/// arranged in a 2-column by 3-row grid (6 QR codes per page).
Future<Uint8List> buildQrPdf(List<QrPayload> payloads) async {
  final pdf = pw.Document();
  const itemsPerPage = 6; // 2 columns x 3 rows

  for (var i = 0; i < payloads.length; i += itemsPerPage) {
    final pageItems = payloads.sublist(
      i,
      (i + itemsPerPage > payloads.length) ? payloads.length : i + itemsPerPage,
    );

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (context) {
          return pw.GridView(
            crossAxisCount: 2,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            childAspectRatio: 0.95,
            children: pageItems.map((p) {
              return pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey400, width: 0.8),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Column(
                  mainAxisAlignment: pw.MainAxisAlignment.center,
                  children: [
                    pw.BarcodeWidget(
                      barcode: pw.Barcode.qrCode(),
                      data: p.toQrString(),
                      width: 115,
                      height: 115,
                    ),
                    pw.SizedBox(height: 8),
                    pw.Text(
                      p.nama ?? '-',
                      style: pw.TextStyle(
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                      ),
                      textAlign: pw.TextAlign.center,
                      maxLines: 2,
                    ),
                    if (p.instansi != null && p.instansi!.isNotEmpty)
                      pw.Text(
                        p.instansi!,
                        style: const pw.TextStyle(
                          fontSize: 10,
                          color: PdfColors.grey700,
                        ),
                        textAlign: pw.TextAlign.center,
                        maxLines: 1,
                      ),
                    if (p.noMeja != null && p.noMeja!.isNotEmpty)
                      pw.Text(
                        'Meja: ${p.noMeja}',
                        style: const pw.TextStyle(
                          fontSize: 10,
                          color: PdfColors.grey700,
                        ),
                        textAlign: pw.TextAlign.center,
                      ),
                  ],
                ),
              );
            }).toList(),
          );
        },
      ),
    );
  }

  return pdf.save();
}
