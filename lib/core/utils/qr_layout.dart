import 'dart:ui';

import 'package:qr_flutter/qr_flutter.dart';

/// Badge physical dimensions in millimeters.
const double badgeWidthMm = 90;
const double badgeHeightMm = 54;

/// 72 DPI → 1mm = 72/25.4 dp
const double mmToDp = 72.0 / 25.4;

/// 72 DPI → 1mm = 72/25.4 pt (for PDF)
const double mmToPt = 72.0 / 25.4;

/// Compute QR pixel size from badge width and config percentage.
/// If [maxHeight] is provided (e.g., available vertical space in layout),
/// the QR size is clamped to not exceed it.
double computeQrSize(double width, double qrSizePercent, {double? maxHeight}) {
  final targetSize = width * qrSizePercent;
  if (maxHeight != null && maxHeight < targetSize) {
    return maxHeight;
  }
  return targetSize;
}

/// Draw a real QR code on [canvas] at [position] with size [qrSize].
/// Uses [QrPainter] internally so output matches [QrImageView] exactly.
/// Light modules are transparent, so the canvas background shows through.
void drawQrOnCanvas(
  Canvas canvas,
  Offset position,
  double qrSize,
  String data, {
  int version = QrVersions.auto,
  int errorCorrectionLevel = QrErrorCorrectLevel.M,
  bool gapless = false,
  Color? darkColor,
}) {
  final painter = QrPainter(
    data: data,
    version: version,
    errorCorrectionLevel: errorCorrectionLevel,
    gapless: gapless,
    dataModuleStyle: QrDataModuleStyle(
      dataModuleShape: QrDataModuleShape.square,
      color: darkColor ?? const Color(0xFF000000),
    ),
    eyeStyle: QrEyeStyle(
      eyeShape: QrEyeShape.square,
      color: darkColor ?? const Color(0xFF000000),
    ),
  );

  canvas.save();
  canvas.translate(position.dx, position.dy);
  painter.paint(canvas, Size(qrSize, qrSize));
  canvas.restore();
}

/// Generate a [Picture] of a QR code at given [size].
/// Can be used to draw QR efficiently on multiple canvases.
Picture qrToPicture(
  double size,
  String data, {
  int version = QrVersions.auto,
  int errorCorrectionLevel = QrErrorCorrectLevel.M,
  bool gapless = false,
  Color? darkColor,
}) {
  final painter = QrPainter(
    data: data,
    version: version,
    errorCorrectionLevel: errorCorrectionLevel,
    gapless: gapless,
    dataModuleStyle: QrDataModuleStyle(
      dataModuleShape: QrDataModuleShape.square,
      color: darkColor ?? const Color(0xFF000000),
    ),
    eyeStyle: QrEyeStyle(
      eyeShape: QrEyeShape.square,
      color: darkColor ?? const Color(0xFF000000),
    ),
  );
  return painter.toPicture(size);
}
