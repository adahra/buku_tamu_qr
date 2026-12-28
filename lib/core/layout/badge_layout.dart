import 'package:material_ui/material_ui.dart';

import 'package:hadir/core/models/badge_config.dart';

/// Centralized badge layout math.
/// All badge rendering paths (widget preview, renderToImage, BadgeCapture, PDF export)
/// must use these pure functions to guarantee consistent geometry and text sizing.
class BadgeLayout {
  // Physical dimensions (mm) — landscape default
  static const double badgeWidthMm = 90;
  static const double badgeHeightMm = 54;
  static const double gapMm = 3;
  static const double borderWidthPt = 1;
  static const double borderRadius = 4;

  // Default DPI constants
  static const double baseDpi = 72;
  static const double exportDpi = 300;

  // Conversion
  static double mmToDp(double mm) => mm * 72.0 / 25.4;
  static double mmToPt(double mm) => mm * 72.0 / 25.4;

  /// Orientation-aware width/height in mm.
  static double badgeWidth(BadgeOrientation o) => o.widthMm;
  static double badgeHeight(BadgeOrientation o) => o.heightMm;

  // Badge size in logical pixels (dp) at given scale
  static double badgeWidthDp({
    double scale = 1.0,
    BadgeOrientation o = BadgeOrientation.landscape,
  }) => mmToDp(o.widthMm) * scale;
  static double badgeHeightDp({
    double scale = 1.0,
    BadgeOrientation o = BadgeOrientation.landscape,
  }) => mmToDp(o.heightMm) * scale;

  /// QR pixel size from badge width and config percentage.
  /// If [maxHeight] is provided, QR size is clamped to not exceed it.
  /// Used by widget preview, renderToImage, and PDF export.
  static double qrPixels(
    BadgeConfig config,
    double badgeWidth, {
    double? maxHeight,
  }) {
    final targetSize = badgeWidth * config.qrSizePercent;
    if (maxHeight != null && maxHeight < targetSize) {
      return maxHeight;
    }
    return targetSize;
  }

  /// Default inner margins (8 dp each side).
  static EdgeInsets contentMargins({double scale = 1.0}) =>
      EdgeInsets.all(8 * scale);

  /// Content width = badge width minus both inner margins (8 dp each side), in dp.
  /// Caller must multiply by pixelRatio to get pixels if needed.
  static double contentWidth(BadgeConfig config, double badgeWidthDp) {
    final margins = contentMargins();
    return badgeWidthDp - margins.horizontal * 2;
  }

  /// Content width in pixels: converts dp-based width to pixels using pixelRatio.
  static double contentWidthPixels(
    BadgeConfig config,
    double badgeWidthDp,
    double pixelRatio,
  ) {
    final dpWidth = contentWidth(config, badgeWidthDp);
    return dpWidth * pixelRatio;
  }

  /// PixelRatio to convert from 72 DPI to target DPI.
  static double pixelRatioForDpi(double dpi) => dpi / baseDpi;

  /// Default text style (used for instansi/noMeja): Black, 12px, height 1.3.
  static TextStyle textStyle({
    double pixelRatio = 1.0,
    double fontSize = 12,
  }) {
    return TextStyle(
      color: Colors.black,
      fontSize: fontSize * pixelRatio,
      height: 1.3,
    );
  }

  /// Nama text style (bold, slightly larger): Black, 16px, bold, height 1.2.
  static TextStyle nameStyle({
    double pixelRatio = 1.0,
    double fontSize = 16,
  }) {
    return TextStyle(
      color: Colors.black,
      fontSize: fontSize * pixelRatio,
      fontWeight: FontWeight.bold,
      height: 1.2,
    );
  }

  /// Small text style (event name, logo label): Grey.shade700, 10px, height 1.3.
  static TextStyle smallStyle({double pixelRatio = 1.0}) {
    return TextStyle(
      color: Colors.grey.shade700,
      fontSize: 10 * pixelRatio,
      height: 1.3,
    );
  }

  /// Check if text fits within maxWidth with given pixelRatio.
  /// Returns true if text width ≤ maxWidth AND not truncated.
  static bool fitsWithin(TextSpan span, double maxWidth, double pixelRatio) {
    final tp = TextPainter(
      text: span,
      textDirection: TextDirection.ltr,
      maxLines: 1,
    );
    tp.layout(maxWidth: maxWidth);
    final fits = tp.width <= maxWidth && !tp.didExceedMaxLines;
    tp.dispose();
    return fits;
  }
}
