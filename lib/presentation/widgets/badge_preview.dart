import 'dart:convert';
import 'dart:ui' as ui;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:hadir/core/layout/badge_layout.dart';
import 'package:hadir/core/models/badge_config.dart';
import 'package:hadir/core/utils/qr_layout.dart';
import 'package:hadir/domain/models/guest.dart';
import 'package:hadir/domain/models/qr_payload.dart';

/// Reusable badge preview widget (90×54mm credit card size).
/// Used in designer screen, PDF export, and thermal printing.
class BadgePreview extends StatelessWidget {
  final GuestModel guest;
  final BadgeConfig config;
  final double scale; // 1.0 = actual size (90×54mm in logical pixels at 72 DPI)
  final bool showBorder;

  const BadgePreview({
    super.key,
    required this.guest,
    required this.config,
    this.scale = 1.0,
    this.showBorder = true,
  });

  /// Guest contoh untuk preview dan uji cetak. Satu definisi, dipakai
  /// badge designer, halaman preview, dan layar pengaturan printer.
  static GuestModel sampleGuest() {
    final DateTime now = DateTime.now();
    return GuestModel(
      id: 0,
      qrPayload: QrPayload(
        id: 'preview',
        nama: 'Nama Tamu',
        instansi: 'Instansi Contoh',
        noMeja: 'A1',
      ).toJson(),
      nama: 'Nama Tamu',
      instansi: 'Instansi Contoh',
      noMeja: 'A1',
      scannedAt: now,
      createdAt: now,
    );
  }

  /// Render badge to image bytes (for PDF/thermal printing).
  /// Returns PNG bytes at 300 DPI (1063×638 px for 90×54mm).
  static Future<Uint8List> renderToImage({
    required GuestModel guest,
    required BadgeConfig config,
    double dpi = 300,
  }) async {
    final double pixelRatio = BadgeLayout.pixelRatioForDpi(dpi);
    final double width = BadgeLayout.badgeWidthDp() * pixelRatio;
    final double height = BadgeLayout.badgeHeightDp() * pixelRatio;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // Draw badge background
    final paint = Paint()..color = Colors.white;
    canvas.drawRect(Rect.fromLTWH(0, 0, width, height), paint);

    // Draw border
    final borderPaint = Paint()
      ..color = Colors.grey.shade400
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1 * pixelRatio;
    canvas.drawRect(Rect.fromLTWH(0, 0, width, height), borderPaint);

    // Inner content area
    final marginPx = 8 * pixelRatio;
    final contentWidth = width - 2 * marginPx;
    double y = marginPx;

    // Text styles (single source of truth via BadgeLayout)
    final textStyle = BadgeLayout.textStyle(pixelRatio: pixelRatio);
    final nameStyle = BadgeLayout.nameStyle(pixelRatio: pixelRatio);
    final smallStyle = BadgeLayout.smallStyle(pixelRatio: pixelRatio);

    // Event name
    if (config.eventName.isNotEmpty) {
      final tp = TextPainter(
        text: TextSpan(text: config.eventName, style: smallStyle),
        textDirection: TextDirection.ltr,
        textAlign: config.textAlign,
        maxLines: 1,
        ellipsis: '…',
      );
      tp.layout(maxWidth: contentWidth);
      tp.paint(canvas, Offset(marginPx, y));
      y += tp.height + 4 * pixelRatio;
    }

    // Nama
    if (config.showNama && guest.nama.isNotEmpty) {
      final tp = TextPainter(
        text: TextSpan(text: guest.nama, style: nameStyle),
        textDirection: TextDirection.ltr,
        textAlign: config.textAlign,
        maxLines: 2,
        ellipsis: '…',
      );
      tp.layout(maxWidth: contentWidth);
      tp.paint(canvas, Offset(marginPx, y));
      y += tp.height + 2 * pixelRatio;
    }

    // Instansi
    if (config.showInstansi &&
        guest.instansi != null &&
        guest.instansi!.isNotEmpty) {
      final tp = TextPainter(
        text: TextSpan(text: guest.instansi, style: textStyle),
        textDirection: TextDirection.ltr,
        textAlign: config.textAlign,
        maxLines: 1,
        ellipsis: '…',
      );
      tp.layout(maxWidth: contentWidth);
      tp.paint(canvas, Offset(marginPx, y));
      y += tp.height + 2 * pixelRatio;
    }

    // No Meja
    if (config.showNoMeja && guest.noMeja != null && guest.noMeja!.isNotEmpty) {
      final tp = TextPainter(
        text: TextSpan(text: 'Meja: ${guest.noMeja}', style: textStyle),
        textDirection: TextDirection.ltr,
        textAlign: config.textAlign,
        maxLines: 1,
        ellipsis: '…',
      );
      tp.layout(maxWidth: contentWidth);
      tp.paint(canvas, Offset(marginPx, y));
      y += tp.height + 6 * pixelRatio;
    }

    // QR Code (real scannable code)
    final qrSize = BadgeLayout.qrPixels(config, width);
    final qrX = (width - qrSize) / 2;
    drawQrOnCanvas(
      canvas,
      Offset(qrX, y),
      qrSize,
      guest.qrPayload,
      version: QrVersions.auto,
      errorCorrectionLevel: QrErrorCorrectLevel.M,
      gapless: false,
      darkColor: Colors.black,
    );

    final picture = recorder.endRecording();
    final img = await picture.toImage(width.toInt(), height.toInt());
    final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
    return byteData!.buffer.asUint8List();
  }

  @override
  Widget build(BuildContext context) {
    final double width = BadgeLayout.badgeWidthDp(scale: scale);
    final double height = BadgeLayout.badgeHeightDp(scale: scale);
    final double margin = 8 * scale;
    final logoBytes = config.showLogo ? _decodeLogo(config) : null;
    final backgroundBytes = _decodeBackground(config);

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        border: showBorder
            ? Border.all(color: Colors.grey.shade400, width: 1)
            : null,
        borderRadius: BorderRadius.circular(4 * scale),
        image: backgroundBytes == null
            ? null
            : DecorationImage(
                image: MemoryImage(backgroundBytes),
                fit: BoxFit.cover,
                opacity: config.backgroundOpacity.clamp(0.0, 1.0),
              ),
      ),
      padding: EdgeInsets.all(margin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Logo event (base64) atau nama event
          if (logoBytes != null)
            Container(
              height: 40 * scale,
              alignment: Alignment.center,
              child: Image.memory(
                logoBytes,
                fit: BoxFit.contain,
                gaplessPlayback: true,
              ),
            )
          else if (config.eventName.isNotEmpty)
            Text(
              config.eventName,
              style: BadgeLayout.smallStyle(pixelRatio: scale).copyWith(
                fontWeight: FontWeight.w500,
                color: Colors.grey.shade600,
              ),
              textAlign: config.textAlign,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          if (logoBytes != null || config.eventName.isNotEmpty)
            SizedBox(height: 6 * scale),

          // Nama
          if (config.showNama && guest.nama.isNotEmpty)
            Flexible(
              child: Text(
                guest.nama,
                style: BadgeLayout.nameStyle(pixelRatio: scale).copyWith(
                  fontSize: 14 * scale, // widget tree uses 14 for nama
                ),
                textAlign: config.textAlign,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),

          // Instansi
          if (config.showInstansi &&
              guest.instansi != null &&
              guest.instansi!.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(top: 2 * scale),
              child: Text(
                guest.instansi!,
                style: BadgeLayout.smallStyle(pixelRatio: scale),
                textAlign: config.textAlign,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),

          // No Meja
          if (config.showNoMeja &&
              guest.noMeja != null &&
              guest.noMeja!.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(top: 2 * scale),
              child: Text(
                'Meja: ${guest.noMeja}',
                style: BadgeLayout.smallStyle(pixelRatio: scale),
                textAlign: config.textAlign,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),

          // QR Code
          if (config.showQrCode)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(top: 4 * scale),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final qrSize = BadgeLayout.qrPixels(config, width);
                    return Align(
                      alignment: Alignment(
                        (config.qrHorizontalPercent - 0.5) * 2,
                        (config.qrVerticalPercent - 0.5) * 2,
                      ),
                      child: SizedBox(
                        width: qrSize,
                        height: qrSize,
                        child: QrImageView(
                          data: guest.qrPayload,
                          version: QrVersions.auto,
                          size: qrSize,
                          backgroundColor: Colors.white,
                          gapless: false,
                          errorCorrectionLevel: QrErrorCorrectLevel.M,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Decodes [BadgeConfig.logoBase64] into image bytes, or null if absent/invalid.
Uint8List? _decodeLogo(BadgeConfig config) => _decodeBase64(config.logoBase64);

/// Decodes [BadgeConfig.backgroundBase64] into image bytes, or null.
Uint8List? _decodeBackground(BadgeConfig config) =>
    _decodeBase64(config.backgroundBase64);

Uint8List? _decodeBase64(String? encoded) {
  if (encoded == null || encoded.isEmpty) return null;
  try {
    final bytes = base64Decode(encoded);
    return bytes.isEmpty ? null : bytes;
  } catch (_) {
    return null;
  }
}

/// Widget for capturing badge as image (for PDF/thermal export).
class BadgeCapture extends StatefulWidget {
  final GuestModel guest;
  final BadgeConfig config;
  final Future<void> Function(Uint8List pngBytes)? onCaptured;

  const BadgeCapture({
    super.key,
    required this.guest,
    required this.config,
    this.onCaptured,
  });

  @override
  State<BadgeCapture> createState() => _BadgeCaptureState();
}

class _BadgeCaptureState extends State<BadgeCapture> {
  final GlobalKey _badgeKey = GlobalKey();

  Future<void> capture() async {
    try {
      RenderRepaintBoundary boundary =
          _badgeKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      ui.Image image = await boundary.toImage(
        pixelRatio: BadgeLayout.pixelRatioForDpi(BadgeLayout.exportDpi),
      );
      ByteData? byteData = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (byteData != null && widget.onCaptured != null) {
        await widget.onCaptured!(byteData.buffer.asUint8List());
      }
    } catch (e) {
      debugPrint('Badge capture error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      key: _badgeKey,
      child: BadgePreview(
        guest: widget.guest,
        config: widget.config,
        scale: 1.0,
        showBorder: false,
      ),
    );
  }
}
