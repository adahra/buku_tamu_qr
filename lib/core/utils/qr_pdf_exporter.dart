import 'package:material_ui/material_ui.dart';

import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:hadir/core/models/badge_config.dart';
import 'package:hadir/domain/models/qr_payload.dart';

/// Builds an A4 PDF document containing QR codes for all [payloads],
/// arranged in a 2-column by 3-row grid (6 QR codes per page).
/// Uses [config] for styling (logo, alignment, QR size, shown fields).
Future<Uint8List> buildQrPdf(
  List<QrPayload> payloads, {
  required BadgeConfig config,
  Uint8List? logoBytes,
  Uint8List? backgroundBytes,
}) async {
  final pdf = pw.Document();
  // Orientation-aware grid: portrait uses 3 columns, landscape uses 2
  final int effectiveItemsPerRow =
      config.badgeOrientation == BadgeOrientation.portrait ? 3 : 2;
  final int effectiveItemsPerPage =
      effectiveItemsPerRow *
      (config.badgeOrientation == BadgeOrientation.portrait ? 2 : 3);

  // Basis ukuran QR: 345pt (3× basis lama 115pt) agar kode cukup besar
  // dan mudah dipindai saat dicetak. FittedBox di bawah menjaga QR tetap
  // muat bila ruang kartu lebih kecil dari ukuran yang diminta.
  final qrSize = 345 * config.qrSizePercent;

  pw.MemoryImage? logoImage;
  if (logoBytes != null) {
    logoImage = pw.MemoryImage(logoBytes);
  }

  final backgroundImage = backgroundBytes == null
      ? null
      : pw.MemoryImage(backgroundBytes);

  for (var i = 0; i < payloads.length; i += effectiveItemsPerPage) {
    final pageItems = payloads.sublist(
      i,
      (i + effectiveItemsPerPage > payloads.length)
          ? payloads.length
          : i + effectiveItemsPerPage,
    );

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (context) {
          return pw.GridView(
            crossAxisCount: effectiveItemsPerRow,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            childAspectRatio: 0.95,
            children: pageItems.map((p) {
              final children = <pw.Widget>[];

              if (logoImage != null && config.showLogo) {
                children.add(
                  pw.Container(
                    width: double.infinity,
                    height: 115 * config.qrSizePercent,
                    alignment: pw.Alignment.center,
                    child: pw.Image(logoImage),
                  ),
                );
              }

              children.add(pw.SizedBox(height: 8));

              if (config.showNama) {
                children.add(
                  pw.Text(
                    p.nama ?? '-',
                    style: const pw.TextStyle(
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                    ),
                    textAlign: config.textAlign == TextAlign.left
                        ? pw.TextAlign.left
                        : config.textAlign == TextAlign.center
                        ? pw.TextAlign.center
                        : pw.TextAlign.right,
                    maxLines: 2,
                  ),
                );
              }

              if (config.showInstansi &&
                  p.instansi != null &&
                  p.instansi!.isNotEmpty) {
                children.add(pw.SizedBox(height: 4));
                children.add(
                  pw.Text(
                    p.instansi!,
                    style: const pw.TextStyle(
                      fontSize: 10,
                      color: PdfColors.grey700,
                    ),
                    textAlign: config.textAlign == TextAlign.left
                        ? pw.TextAlign.left
                        : config.textAlign == TextAlign.center
                        ? pw.TextAlign.center
                        : pw.TextAlign.right,
                    maxLines: 1,
                  ),
                );
              }

              if (config.showNoMeja &&
                  p.noMeja != null &&
                  p.noMeja!.isNotEmpty) {
                children.add(pw.SizedBox(height: 4));
                children.add(
                  pw.Text(
                    'Meja: ${p.noMeja}',
                    style: const pw.TextStyle(
                      fontSize: 10,
                      color: PdfColors.grey700,
                    ),
                    textAlign: config.textAlign == TextAlign.left
                        ? pw.TextAlign.left
                        : config.textAlign == TextAlign.center
                        ? pw.TextAlign.center
                        : pw.TextAlign.right,
                  ),
                );
              }

              if (config.showQrCode) {
                children.add(pw.SizedBox(height: 8));
                children.add(
                  pw.Expanded(
                    child: pw.Align(
                      alignment: pw.Alignment(
                        (config.qrHorizontalPercent - 0.5) * 2,
                        -(config.qrVerticalPercent - 0.5) * 2,
                      ),
                      child: pw.FittedBox(
                        fit: pw.BoxFit.contain,
                        child: pw.BarcodeWidget(
                          data: p.toQrString(),
                          barcode: pw.Barcode.qrCode(),
                          width: qrSize,
                          height: qrSize,
                          backgroundColor: PdfColors.white,
                          padding: const pw.EdgeInsets.all(2),
                        ),
                      ),
                    ),
                  ),
                );
              }

              final card = pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey400, width: 0.8),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Column(
                  mainAxisAlignment: pw.MainAxisAlignment.center,
                  crossAxisAlignment: config.textAlign == TextAlign.left
                      ? pw.CrossAxisAlignment.start
                      : config.textAlign == TextAlign.center
                      ? pw.CrossAxisAlignment.center
                      : pw.CrossAxisAlignment.end,
                  children: children,
                ),
              );

              if (backgroundImage == null) return card;

              return pw.Stack(
                children: [
                  pw.Positioned(
                    left: 0,
                    top: 0,
                    right: 0,
                    bottom: 0,
                    child: pw.ClipRRect(
                      horizontalRadius: 8,
                      verticalRadius: 8,
                      child: pw.Opacity(
                        opacity: config.backgroundOpacity.clamp(0.0, 1.0),
                        child: pw.Image(backgroundImage, fit: pw.BoxFit.cover),
                      ),
                    ),
                  ),
                  card,
                ],
              );
            }).toList(),
          );
        },
      ),
    );
  }

  return pdf.save();
}
