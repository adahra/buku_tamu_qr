import 'dart:ui' as ui;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:registrasi_tamu/core/models/badge_config.dart';
import 'package:registrasi_tamu/core/utils/qr_layout.dart';
import 'package:registrasi_tamu/domain/models/guest.dart';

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

  /// Render badge to image bytes (for PDF/thermal printing).
  /// Returns PNG bytes at 300 DPI (1063×638 px for 90×54mm).
  static Future<Uint8List> renderToImage({
    required GuestModel guest,
    required BadgeConfig config,
    double dpi = 300,
  }) async {
    const double badgeWidthMm = 90;
    const double badgeHeightMm = 54;
    final double pixelRatio = dpi / 72.0;
    final double width = badgeWidthMm / 25.4 * dpi;
    final double height = badgeHeightMm / 25.4 * dpi;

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

    // Text styles
    final textStyle = TextStyle(
      color: Colors.black,
      fontSize: 12 * pixelRatio,
      height: 1.3,
    );
    final nameStyle = TextStyle(
      color: Colors.black,
      fontSize: 16 * pixelRatio,
      fontWeight: FontWeight.bold,
      height: 1.2,
    );
    final smallStyle = TextStyle(
      color: Colors.grey.shade700,
      fontSize: 10 * pixelRatio,
      height: 1.3,
    );

    // Event name
    if (config.eventName.isNotEmpty) {
      final tp = TextPainter(
        text: TextSpan(text: config.eventName, style: smallStyle),
        textDirection: TextDirection.ltr,
        textAlign: config.textAlign,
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
      );
      tp.layout(maxWidth: contentWidth);
      tp.paint(canvas, Offset(marginPx, y));
      y += tp.height + 6 * pixelRatio;
    }

    // QR Code (real scannable code)
    if (config.showQrCode) {
      final qrSize = computeQrSize(width, config.qrSizePercent);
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
    }

    final picture = recorder.endRecording();
    final img = await picture.toImage(width.toInt(), height.toInt());
    final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
    return byteData!.buffer.asUint8List();
  }

  @override
  Widget build(BuildContext context) {
    const double badgeWidthMm = 90;
    const double badgeHeightMm = 54;
    const double mmToDp = 72.0 / 25.4; // 1mm = 72/25.4 dp at 72 DPI
    final double width = badgeWidthMm * mmToDp * scale;
    final double height = badgeHeightMm * mmToDp * scale;
    final double margin = 8 * scale;

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        border: showBorder
            ? Border.all(color: Colors.grey.shade400, width: 1)
            : null,
        borderRadius: BorderRadius.circular(4 * scale),
      ),
      padding: EdgeInsets.all(margin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Logo placeholder (actual image loaded in designer)
          if (config.logoPath != null)
            Container(
              height: 40 * scale,
              alignment: Alignment.center,
              child: Icon(
                Icons.image,
                size: 30 * scale,
                color: Colors.grey.shade400,
              ),
            )
          else if (config.eventName.isNotEmpty)
            Text(
              config.eventName,
              style: TextStyle(
                fontSize: 10 * scale,
                color: Colors.grey.shade600,
                fontWeight: FontWeight.w500,
              ),
              textAlign: config.textAlign,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          if (config.logoPath != null || config.eventName.isNotEmpty)
            SizedBox(height: 6 * scale),

          // Nama
          if (config.showNama && guest.nama.isNotEmpty)
            Flexible(
              child: Text(
                guest.nama,
                style: TextStyle(
                  fontSize: 14 * scale,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                  height: 1.2,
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
                style: TextStyle(
                  fontSize: 10 * scale,
                  color: Colors.grey.shade700,
                  height: 1.3,
                ),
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
                style: TextStyle(
                  fontSize: 10 * scale,
                  color: Colors.grey.shade700,
                  height: 1.3,
                ),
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
                    final qrSize = computeQrSize(
                      width,
                      config.qrSizePercent,
                      maxHeight: constraints.maxHeight.isFinite
                          ? constraints.maxHeight
                          : null,
                    );
                    return Align(
                      alignment: Alignment.bottomCenter,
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
      ui.Image image = await boundary.toImage(pixelRatio: 3.0); // ~300 DPI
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
