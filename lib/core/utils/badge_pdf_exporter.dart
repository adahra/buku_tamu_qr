import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:registrasi_tamu/core/models/badge_config.dart';
import 'package:registrasi_tamu/core/utils/qr_layout.dart';
import 'package:registrasi_tamu/domain/models/guest.dart';

/// Exports badges to PDF (A4, 2×5 grid = 10 badges per page).
/// Each badge: 90×54mm (credit card size).
class BadgePdfExporter {
  static const double badgeWidthMm = 90;
  static const double badgeHeightMm = 54;
  static const int badgesPerRow = 2;
  static const int badgesPerCol = 5;
  static const int badgesPerPage = badgesPerRow * badgesPerCol; // 10
  static const double gapMm = 3; // gap between badges

  /// Generate PDF with badges for all guests.
  /// Returns PDF bytes (Uint8List).
  static Future<Uint8List> generate({
    required List<GuestModel> guests,
    required BadgeConfig config,
    String? filename,
  }) async {
    final pdf = pw.Document();

    // Calculate layout
    final pageWidth = PdfPageFormat.a4.width; // 595.28 pts
    final pageHeight = PdfPageFormat.a4.height; // 841.89 pts
    final badgeWidth = _mmToPt(badgeWidthMm);
    final badgeHeight = _mmToPt(badgeHeightMm);
    final gap = _mmToPt(gapMm);

    final totalWidth = badgesPerRow * badgeWidth + (badgesPerRow - 1) * gap;
    final startX = (pageWidth - totalWidth) / 2;
    final startY =
        (pageHeight - (badgesPerCol * badgeHeight + (badgesPerCol - 1) * gap)) /
        2;

    // Load logo image if provided
    pw.MemoryImage? logoImage;
    if (config.logoPath != null) {
      // Note: logoPath is a file path. For PDF, we'd need to load the file.
      // This is handled in the designer screen by passing the image bytes.
      // For now, we'll skip logo in PDF if not provided as bytes.
    }

    for (int i = 0; i < guests.length; i += badgesPerPage) {
      final pageGuests = guests.skip(i).take(badgesPerPage).toList();

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: pw.EdgeInsets.zero,
          build: (context) {
            return pw.Stack(
              children: [
                // Background (optional)
                pw.Container(
                  width: pageWidth,
                  height: pageHeight,
                  color: PdfColors.white,
                ),
                // Badge grid
                ...pageGuests.asMap().entries.map((entry) {
                  final index = entry.key;
                  final guest = entry.value;
                  final row = index ~/ badgesPerRow;
                  final col = index % badgesPerRow;

                  final x = startX + col * (badgeWidth + gap);
                  final y = startY + row * (badgeHeight + gap);

                  return pw.Positioned(
                    left: x,
                    top: y,
                    child: _buildBadgeWidget(
                      guest,
                      config,
                      badgeWidth,
                      badgeHeight,
                      logoImage,
                    ),
                  );
                }),
                // Cut lines (optional, for print shop)
                if (false)
                  ..._buildCutLines(
                    startX,
                    startY,
                    badgeWidth,
                    badgeHeight,
                    gap,
                  ),
              ],
            );
          },
        ),
      );
    }

    return pdf.save();
  }

  /// Build a single badge widget for PDF.
  static pw.Widget _buildBadgeWidget(
    GuestModel guest,
    BadgeConfig config,
    double badgeWidth,
    double badgeHeight,
    pw.MemoryImage? logoImage,
  ) {
    // Content
    final children = <pw.Widget>[];

    // Logo or event name
    if (logoImage != null) {
      children.add(
        pw.Container(
          height: 40,
          alignment: pw.Alignment.center,
          child: pw.Image(logoImage, fit: pw.BoxFit.contain),
        ),
      );
      children.add(pw.SizedBox(height: 6));
    } else if (config.eventName.isNotEmpty) {
      children.add(
        pw.Text(
          config.eventName,
          style: pw.TextStyle(
            fontSize: 10,
            color: PdfColors.grey600,
            fontWeight: pw.FontWeight.bold,
          ),
          textAlign: _textAlign(config.textAlign),
        ),
      );
      children.add(pw.SizedBox(height: 6));
    }

    // Nama
    if (config.showNama && guest.nama.isNotEmpty) {
      children.add(
        pw.Text(
          guest.nama,
          style: pw.TextStyle(
            fontSize: 14,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.black,
            lineSpacing: 1.2,
          ),
          textAlign: _textAlign(config.textAlign),
          maxLines: 2,
        ),
      );
    }

    // Instansi
    if (config.showInstansi &&
        guest.instansi != null &&
        guest.instansi!.isNotEmpty) {
      children.add(pw.SizedBox(height: 2));
      children.add(
        pw.Text(
          guest.instansi!,
          style: pw.TextStyle(
            fontSize: 10,
            color: PdfColors.grey700,
            lineSpacing: 1.3,
          ),
          textAlign: _textAlign(config.textAlign),
          maxLines: 1,
        ),
      );
    }

    // No Meja
    if (config.showNoMeja && guest.noMeja != null && guest.noMeja!.isNotEmpty) {
      children.add(pw.SizedBox(height: 2));
      children.add(
        pw.Text(
          'Meja: ${guest.noMeja}',
          style: pw.TextStyle(
            fontSize: 10,
            color: PdfColors.grey700,
            lineSpacing: 1.3,
          ),
          textAlign: _textAlign(config.textAlign),
        ),
      );
    }

    // QR Code
    if (config.showQrCode) {
      children.add(pw.Spacer());
      final qrSize = computeQrSize(badgeWidth, config.qrSizePercent);
      children.add(
        pw.Center(
          child: pw.Container(
            width: qrSize,
            height: qrSize,
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey400),
              color: PdfColors.grey100,
            ),
            alignment: pw.Alignment.center,
            child: pw.Text(
              'QR',
              style: pw.TextStyle(fontSize: 12, color: PdfColors.grey600),
            ),
          ),
        ),
      );
    }

    return pw.Container(
      width: badgeWidth,
      height: badgeHeight,
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey300, width: 1),
        color: PdfColors.white,
      ),
      padding: pw.EdgeInsets.all(8),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  /// Build cut lines for print shop (optional).
  static List<pw.Widget> _buildCutLines(
    double startX,
    double startY,
    double badgeWidth,
    double badgeHeight,
    double gap,
  ) {
    final lines = <pw.Widget>[];
    final lineStyle = pw.BoxDecoration(color: PdfColors.grey400);

    // Vertical cut lines
    for (int col = 0; col <= badgesPerRow; col++) {
      final x = startX + col * (badgeWidth + gap) - gap / 2;
      lines.add(
        pw.Positioned(
          left: x,
          top: startY - 5,
          child: pw.Container(
            width: 1,
            height: badgesPerCol * badgeHeight + (badgesPerCol - 1) * gap + 10,
            decoration: lineStyle,
          ),
        ),
      );
    }

    // Horizontal cut lines
    for (int row = 0; row <= badgesPerCol; row++) {
      final y = startY + row * (badgeHeight + gap) - gap / 2;
      lines.add(
        pw.Positioned(
          left: startX - 5,
          top: y,
          child: pw.Container(
            width: badgesPerRow * badgeWidth + (badgesPerRow - 1) * gap + 10,
            height: 1,
            decoration: lineStyle,
          ),
        ),
      );
    }

    return lines;
  }

  static double _mmToPt(double mm) => mm * 72 / 25.4;

  static pw.TextAlign _textAlign(TextAlign align) {
    switch (align) {
      case TextAlign.left:
        return pw.TextAlign.left;
      case TextAlign.right:
        return pw.TextAlign.right;
      case TextAlign.center:
        return pw.TextAlign.center;
      case TextAlign.justify:
        return pw.TextAlign.justify;
      default:
        return pw.TextAlign.center;
    }
  }
}
