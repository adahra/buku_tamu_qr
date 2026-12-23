import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:hadir/core/models/badge_config.dart';
import 'package:hadir/core/layout/badge_layout.dart';
import 'package:hadir/domain/models/guest.dart';

/// Exports badges to PDF (A4, 2×5 grid = 10 badges per page).
/// Each badge: 90×54mm (credit card size) with dashed cut lines.
///
/// Layout mirrors [BadgePreview]: text flows from the top, the QR code is
/// aligned inside the remaining space using the config position percentages.
class BadgePdfExporter {
  // Layout constants from BadgeLayout (single source of truth)
  static const double badgeWidthMm = BadgeLayout.badgeWidthMm;
  static const double badgeHeightMm = BadgeLayout.badgeHeightMm;
  static const double gapMm = BadgeLayout.gapMm;

  // PDF-specific layout (grid arrangement)
  static const int badgesPerRow = 2;
  static const int badgesPerCol = 5;
  static const int badgesPerPage = badgesPerRow * badgesPerCol; // 10

  // Cut line style (PDF-specific)
  static const double _dashMm = 2.5;
  static const double _dashGapMm = 1.5;

  /// Generate PDF with badges for all guests.
  /// [logoBytes] overrides [BadgeConfig.logoBase64] when provided.
  /// [backgroundBytes] overrides [BadgeConfig.backgroundBase64] when provided.
  static Future<Uint8List> generate({
    required List<GuestModel> guests,
    required BadgeConfig config,
    Uint8List? logoBytes,
    Uint8List? backgroundBytes,
    String? filename,
  }) async {
    final pdf = pw.Document();

    final pageWidth = PdfPageFormat.a4.width;
    final pageHeight = PdfPageFormat.a4.height;
    final badgeWidth = BadgeLayout.mmToPt(badgeWidthMm);
    final badgeHeight = BadgeLayout.mmToPt(badgeHeightMm);
    final gap = BadgeLayout.mmToPt(gapMm);

    final totalWidth = badgesPerRow * badgeWidth + (badgesPerRow - 1) * gap;
    final startX = (pageWidth - totalWidth) / 2;
    final startY =
        (pageHeight - (badgesPerCol * badgeHeight + (badgesPerCol - 1) * gap)) /
        2;

    final pw.MemoryImage? logoImage = _resolveLogo(config, logoBytes);
    final pw.MemoryImage? backgroundImage = _resolveBackground(
      config,
      backgroundBytes,
    );

    for (int i = 0; i < guests.length; i += badgesPerPage) {
      final pageGuests = guests.skip(i).take(badgesPerPage).toList();

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: pw.EdgeInsets.zero,
          build: (context) {
            return pw.Stack(
              children: [
                pw.Container(
                  width: pageWidth,
                  height: pageHeight,
                  color: PdfColors.white,
                ),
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
                    child: _buildBadgeWithCutLines(
                      guest,
                      config,
                      badgeWidth,
                      badgeHeight,
                      logoImage,
                      backgroundImage,
                    ),
                  );
                }),
              ],
            );
          },
        ),
      );
    }

    return pdf.save();
  }

  /// Decodes the logo either from the explicit bytes or from the config base64.
  static pw.MemoryImage? _resolveLogo(BadgeConfig config, Uint8List? bytes) {
    if (!config.showLogo) return null;
    if (bytes != null && bytes.isNotEmpty) return pw.MemoryImage(bytes);
    final encoded = config.logoBase64;
    if (encoded == null || encoded.isEmpty) return null;
    try {
      final decoded = base64Decode(encoded);
      if (decoded.isEmpty) return null;
      return pw.MemoryImage(decoded);
    } catch (_) {
      return null;
    }
  }

  /// Decodes the background either from the explicit bytes or the config base64.
  static pw.MemoryImage? _resolveBackground(
    BadgeConfig config,
    Uint8List? bytes,
  ) {
    if (bytes != null && bytes.isNotEmpty) return pw.MemoryImage(bytes);
    final encoded = config.backgroundBase64;
    if (encoded == null || encoded.isEmpty) return null;
    try {
      final decoded = base64Decode(encoded);
      if (decoded.isEmpty) return null;
      return pw.MemoryImage(decoded);
    } catch (_) {
      return null;
    }
  }

  /// Badge content followed by a dashed cut-line rectangle.
  static pw.Widget _buildBadgeWithCutLines(
    GuestModel guest,
    BadgeConfig config,
    double badgeWidth,
    double badgeHeight,
    pw.MemoryImage? logoImage,
    pw.MemoryImage? backgroundImage,
  ) {
    return pw.Stack(
      children: [
        if (backgroundImage != null)
          pw.Positioned(
            left: 0,
            top: 0,
            right: 0,
            bottom: 0,
            child: pw.Opacity(
              opacity: config.backgroundOpacity.clamp(0.0, 1.0),
              child: pw.Image(backgroundImage, fit: pw.BoxFit.cover),
            ),
          ),
        _buildBadgeWidget(guest, config, badgeWidth, badgeHeight, logoImage),
        pw.CustomPaint(
          size: PdfPoint(badgeWidth, badgeHeight),
          painter: (PdfGraphics canvas, PdfPoint size) =>
              _paintCutLines(canvas, size),
        ),
      ],
    );
  }

  /// Draws a dashed rectangle just inside the badge bounds.
  static void _paintCutLines(PdfGraphics canvas, PdfPoint size) {
    final dash = BadgeLayout.mmToPt(_dashMm);
    final gap = BadgeLayout.mmToPt(_dashGapMm);
    canvas
      ..setStrokeColor(PdfColors.grey500)
      ..setLineWidth(0.5)
      ..setLineDashPattern([dash, gap]);

    // Rectangle, inset slightly so the line stays on the page.
    const inset = 0.5;
    canvas.drawRect(inset, inset, size.x - inset * 2, size.y - inset * 2);
    canvas.strokePath();
    canvas.setLineDashPattern(const []);
  }

  /// Build a single badge widget for PDF.
  static pw.Widget _buildBadgeWidget(
    GuestModel guest,
    BadgeConfig config,
    double badgeWidth,
    double badgeHeight,
    pw.MemoryImage? logoImage,
  ) {
    final children = <pw.Widget>[];
    final align = _textAlign(config.textAlign);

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
          style: const pw.TextStyle(
            fontSize: 9,
            color: PdfColors.grey600,
            fontWeight: pw.FontWeight.bold,
          ),
          textAlign: align,
          maxLines: 1,
          overflow: pw.TextOverflow.clip,
        ),
      );
      children.add(pw.SizedBox(height: 4));
    }

    // Nama
    if (config.showNama && guest.nama.isNotEmpty) {
      children.add(
        pw.Text(
          guest.nama,
          style: const pw.TextStyle(
            fontSize: 14,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.black,
            lineSpacing: 1.2,
          ),
          textAlign: align,
          maxLines: 2,
          overflow: pw.TextOverflow.clip,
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
          style: const pw.TextStyle(
            fontSize: 10,
            color: PdfColors.grey700,
            lineSpacing: 1.3,
          ),
          textAlign: align,
          maxLines: 1,
          overflow: pw.TextOverflow.clip,
        ),
      );
    }

    // No Meja
    if (config.showNoMeja && guest.noMeja != null && guest.noMeja!.isNotEmpty) {
      children.add(pw.SizedBox(height: 2));
      children.add(
        pw.Text(
          'Meja: ${guest.noMeja}',
          style: const pw.TextStyle(
            fontSize: 10,
            color: PdfColors.grey700,
            lineSpacing: 1.3,
          ),
          textAlign: align,
          maxLines: 1,
          overflow: pw.TextOverflow.clip,
        ),
      );
    }

    // QR Code — real, scannable, positioned like the on-screen preview.
    if (config.showQrCode) {
      final qrSize = BadgeLayout.qrPixels(config, badgeWidth);
      children.add(
        pw.Expanded(
          child: pw.Padding(
            padding: const pw.EdgeInsets.only(top: 4),
            child: pw.Align(
              alignment: pw.Alignment(
                (config.qrHorizontalPercent - 0.5) * 2,
                (config.qrVerticalPercent - 0.5) * 2,
              ),
              child: pw.BarcodeWidget(
                barcode: pw.Barcode.qrCode(),
                // Sama dengan Ekspor QR PDF: payload terenkripsi.
                data: guest.toQrPayload().toQrString(),
                width: qrSize,
                height: qrSize,
                drawText: false,
                backgroundColor: PdfColors.white,
                padding: const pw.EdgeInsets.all(2),
              ),
            ),
          ),
        ),
      );
    }

    return pw.Container(
      width: badgeWidth,
      height: badgeHeight,
      padding: const pw.EdgeInsets.all(8),
      child: pw.Column(
        crossAxisAlignment: config.textAlign == TextAlign.center
            ? pw.CrossAxisAlignment.center
            : config.textAlign == TextAlign.right
            ? pw.CrossAxisAlignment.end
            : pw.CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  static pw.TextAlign _textAlign(TextAlign align) {
    switch (align) {
      case TextAlign.left:
      case TextAlign.start:
        return pw.TextAlign.left;
      case TextAlign.right:
      case TextAlign.end:
        return pw.TextAlign.right;
      case TextAlign.center:
        return pw.TextAlign.center;
      case TextAlign.justify:
        return pw.TextAlign.justify;
    }
  }
}
