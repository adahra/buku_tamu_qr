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
  static const double gapMm = BadgeLayout.gapMm;

  // PDF-specific layout (grid arrangement) — orientation-aware
  static const int effectiveBadgesPerRowLandscape = 2;
  static const int effectiveBadgesPerColLandscape = 5;
  static const int effectiveBadgesPerPageLandscape =
      effectiveBadgesPerRowLandscape * effectiveBadgesPerColLandscape; // 10
  static const int effectiveBadgesPerRowPortrait = 3;
  static const int effectiveBadgesPerColPortrait = 2;
  static const int effectiveBadgesPerPagePortrait =
      effectiveBadgesPerRowPortrait * effectiveBadgesPerColPortrait; // 6

  // Effective grid dimensions based on badge orientation (set at runtime in [generate])
  // static const values above provide per-orientation defaults; runtime logic selects.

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
    // Orientation-aware badge dimensions
    final double badgeWidthMm =
        config.badgeOrientation.widthMm; // 54 portrait, 90 landscape
    final double badgeHeightMm =
        config.badgeOrientation.heightMm; // 90 portrait, 54 landscape
    final double badgeWidth = BadgeLayout.mmToPt(badgeWidthMm);
    final double badgeHeight = BadgeLayout.mmToPt(badgeHeightMm);
    final gap = BadgeLayout.mmToPt(gapMm);

    // Effective grid dimensions based on badge orientation
    final int effectiveBadgesPerRow =
        config.badgeOrientation == BadgeOrientation.portrait
        ? effectiveBadgesPerRowPortrait
        : effectiveBadgesPerRowLandscape;
    final int effectiveBadgesPerCol =
        config.badgeOrientation == BadgeOrientation.portrait
        ? effectiveBadgesPerColPortrait
        : effectiveBadgesPerColLandscape;
    final int effectiveBadgesPerPage =
        effectiveBadgesPerRow * effectiveBadgesPerCol;

    final totalWidth =
        effectiveBadgesPerRow * badgeWidth + (effectiveBadgesPerRow - 1) * gap;
    final startX = (pageWidth - totalWidth) / 2;
    final startY =
        (pageHeight -
            (effectiveBadgesPerCol * badgeHeight +
                (effectiveBadgesPerCol - 1) * gap)) /
        2;

    final pw.MemoryImage? logoImage = _resolveLogo(config, logoBytes);
    final pw.MemoryImage? backgroundImage = _resolveBackground(
      config,
      backgroundBytes,
    );

    for (int i = 0; i < guests.length; i += effectiveBadgesPerPage) {
      final pageGuests = guests.skip(i).take(effectiveBadgesPerPage).toList();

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
                  final row = index ~/ effectiveBadgesPerRow;
                  final col = index % effectiveBadgesPerRow;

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
    const margin = 8.0;
    final contentHeight = badgeHeight - 2 * margin;
    final stack = <pw.Widget>[];
    final pdfAlign = _alignPdf(config.textAlign);

    // Logo or event name (vp 0.04, tetap)
    if (logoImage != null) {
      stack.add(
        pw.Positioned(
          left: margin,
          top: margin + 0.04 * contentHeight,
          right: margin,
          child: pw.Align(
            alignment: pw.Alignment.center,
            child: pw.Container(
              height: 40,
              alignment: pw.Alignment.center,
              child: pw.Image(logoImage, fit: pw.BoxFit.contain),
            ),
          ),
        ),
      );
    } else if (config.eventName.isNotEmpty) {
      stack.add(
        pw.Positioned(
          left: margin,
          top: margin + 0.04 * contentHeight,
          right: margin,
          child: pw.Align(
            alignment: pdfAlign,
            child: pw.Text(
              config.eventName,
              style: const pw.TextStyle(
                fontSize: 9,
                color: PdfColors.grey600,
                fontWeight: pw.FontWeight.bold,
              ),
              textAlign: _textAlign(config.textAlign),
              maxLines: 1,
              overflow: pw.TextOverflow.clip,
            ),
          ),
        ),
      );
    }

    // Nama
    if (config.showNama && guest.nama.isNotEmpty) {
      stack.add(
        pw.Positioned(
          left: margin,
          top: margin + config.namaVerticalPercent * contentHeight,
          right: margin,
          child: pw.Align(
            alignment: pdfAlign,
            child: pw.Text(
              guest.nama,
              style: pw.TextStyle(
                fontSize: config.namaFontSize,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.black,
                lineSpacing: 1.2,
              ),
              textAlign: _textAlign(config.textAlign),
              maxLines: 2,
              overflow: pw.TextOverflow.clip,
            ),
          ),
        ),
      );
    }

    // Instansi
    final instansi = guest.instansi;
    if (config.showInstansi && instansi != null && instansi.isNotEmpty) {
      stack.add(
        pw.Positioned(
          left: margin,
          top: margin + config.instansiVerticalPercent * contentHeight,
          right: margin,
          child: pw.Align(
            alignment: pdfAlign,
            child: pw.Text(
              instansi,
              style: pw.TextStyle(
                fontSize: config.instansiFontSize,
                color: PdfColors.grey700,
                lineSpacing: 1.3,
              ),
              textAlign: _textAlign(config.textAlign),
              maxLines: 1,
              overflow: pw.TextOverflow.clip,
            ),
          ),
        ),
      );
    }

    // No Meja
    final noMeja = guest.noMeja;
    if (config.showNoMeja && noMeja != null && noMeja.isNotEmpty) {
      stack.add(
        pw.Positioned(
          left: margin,
          top: margin + config.noMejaVerticalPercent * contentHeight,
          right: margin,
          child: pw.Align(
            alignment: pdfAlign,
            child: pw.Text(
              'Meja: $noMeja',
              style: pw.TextStyle(
                fontSize: config.noMejaFontSize,
                color: PdfColors.grey700,
                lineSpacing: 1.3,
              ),
              textAlign: _textAlign(config.textAlign),
              maxLines: 1,
              overflow: pw.TextOverflow.clip,
            ),
          ),
        ),
      );
    }

    // QR Code
    if (config.showQrCode) {
      final qrSize = BadgeLayout.qrPixels(config, badgeWidth);
      stack.add(
        pw.Positioned(
          left: margin,
          top: margin,
          right: margin,
          bottom: margin,
          child: pw.Align(
            alignment: pw.Alignment(
              (config.qrHorizontalPercent - 0.5) * 2,
              -(config.qrVerticalPercent - 0.5) * 2,
            ),
            child: pw.BarcodeWidget(
              barcode: pw.Barcode.qrCode(),
              data: guest.toQrPayload().toQrString(),
              width: qrSize,
              height: qrSize,
              drawText: false,
              backgroundColor: PdfColors.white,
              padding: const pw.EdgeInsets.all(2),
            ),
          ),
        ),
      );
    }

    return pw.Container(
      width: badgeWidth,
      height: badgeHeight,
      child: pw.Stack(children: stack),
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

  static pw.Alignment _alignPdf(TextAlign align) {
    switch (align) {
      case TextAlign.left:
      case TextAlign.start:
        return pw.Alignment.centerLeft;
      case TextAlign.center:
        return pw.Alignment.center;
      case TextAlign.right:
      case TextAlign.end:
        return pw.Alignment.centerRight;
      case TextAlign.justify:
        return pw.Alignment.center;
    }
  }
}
