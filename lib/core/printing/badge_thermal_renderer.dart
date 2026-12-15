import 'dart:convert';
import 'dart:math' as math;

import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:hadir/core/models/badge_config.dart';
import 'package:hadir/core/printing/escpos_text.dart';
import 'package:hadir/core/printing/printer_transport.dart';
import 'package:hadir/domain/models/guest.dart';
import 'package:image/image.dart' as img;
import 'package:qr/qr.dart';

/// Gagal merender badge ke byte ESC/POS (mis. QR tidak muat di kertas).
class EscPosRenderException implements Exception {
  final String message;

  const EscPosRenderException(this.message);

  @override
  String toString() => 'EscPosRenderException: $message';
}

/// Badge tamu → byte ESC/POS. Fungsi murni: tanpa `dart:io`, tanpa provider,
/// dan waktu selalu dioper pemanggil supaya output deterministik.
class BadgeThermalRenderer {
  BadgeThermalRenderer([this._profile]);

  /// Profil kemampuan printer; null = dimuat dari paket `esc_pos_utils_plus`.
  final CapabilityProfile? _profile;

  static const int _maxLogoHeightDots = 96;

  /// Lebar QR maksimum per lebar kertas.
  static const Map<PaperWidth, int> _maxQrDots = <PaperWidth, int>{
    PaperWidth.mm58: 288,
    PaperWidth.mm80: 480,
  };

  static const Map<PaperWidth, int> _maxLogoWidthDots = <PaperWidth, int>{
    PaperWidth.mm58: 288,
    PaperWidth.mm80: 432,
  };

  static const List<String> _monthAbbr = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  /// Skala integer terbesar dengan `modules × scale ≤ maxDots`, minimum 2.
  /// `null` = QR tidak bisa dicetak tanpa turun di bawah ambang keterbacaan.
  static int? qrScale(int modules, int maxDots) {
    if (modules <= 0 || maxDots <= 0) return null;
    final int scale = maxDots ~/ modules;
    return scale >= 2 ? scale : null;
  }

  static int maxQrDots(PaperWidth paper) => _maxQrDots[paper]!;

  Future<Uint8List> render({
    required GuestModel guest,
    required BadgeConfig config,
    required DateTime now,
    PaperWidth paper = PaperWidth.mm58,
    Uint8List? logoBytes,
  }) async {
    final CapabilityProfile profile =
        _profile ?? await CapabilityProfile.load();
    final Generator generator = Generator(
      paper == PaperWidth.mm58 ? PaperSize.mm58 : PaperSize.mm80,
      profile,
    );

    final List<List<int>> chunks = <List<int>>[];
    final int widthDots = paper.dots;

    chunks.add(generator.reset());
    chunks.add(generator.feed(2));

    final Uint8List? logo = logoBytes ?? _decodeLogoBase64(config.logoBase64);
    if (config.showLogo && logo != null) {
      final img.Image? prepared = _prepareLogo(
        logo,
        maxWidth: _maxLogoWidthDots[paper]!,
        maxHeight: _maxLogoHeightDots,
      );
      if (prepared != null) {
        chunks.add(generator.imageRaster(prepared, align: PosAlign.center));
      }
    }

    final String eventName = config.eventName.trim();
    if (eventName.isNotEmpty) {
      chunks.add(
        generator.text(
          truncateDots(eventName, kFontADotsPerChar * 32),
          styles: const PosStyles(align: PosAlign.center),
        ),
      );
    }

    chunks.add(
      generator.text(
        '-' * charsForDots(widthDots),
        styles: const PosStyles(align: PosAlign.center),
      ),
    );

    if (config.showNama && guest.nama.trim().isNotEmpty) {
      // Nama dicetak 2x lebar, jadi karakter per baris separuh font A.
      for (final String line in wrapLines(
        guest.nama,
        widthDots,
        fontDotsPerChar: kFontADotsPerChar * 2,
        maxLines: 2,
      )) {
        chunks.add(
          generator.text(
            line,
            styles: const PosStyles(
              align: PosAlign.center,
              bold: true,
              height: PosTextSize.size2,
              width: PosTextSize.size2,
            ),
          ),
        );
      }
    }

    final String? instansi = guest.instansi;
    if (config.showInstansi && instansi != null && instansi.trim().isNotEmpty) {
      chunks.add(
        generator.text(
          truncateDots(instansi, widthDots),
          styles: const PosStyles(align: PosAlign.center),
        ),
      );
    }

    final String? noMeja = guest.noMeja;
    if (config.showNoMeja && noMeja != null && noMeja.trim().isNotEmpty) {
      chunks.add(
        generator.text(
          truncateDots('Meja: ${noMeja.trim()}', widthDots),
          styles: const PosStyles(align: PosAlign.center, bold: true),
        ),
      );
    }

    if (config.showQrCode) {
      chunks.add(
        generator.imageRaster(
          _qrImage(guest.qrPayload, _maxQrDots[paper]!),
          align: PosAlign.center,
        ),
      );
    }

    chunks.add(
      generator.text(
        _formatStamp(now),
        styles: const PosStyles(
          align: PosAlign.center,
          fontType: PosFontType.fontB,
        ),
      ),
    );

    // cut() sudah menarik kertas 5 baris sebelum memotong.
    chunks.add(generator.cut());

    return Uint8List.fromList(
      chunks.expand((chunk) => chunk).toList(growable: false),
    );
  }

  /// Tanggal dengan singkatan bulan Indonesia, tanpa locale data `intl`
  /// (renderer harus jalan di test unit biasa).
  static String _formatStamp(DateTime dt) {
    final String day = dt.day.toString().padLeft(2, '0');
    final String hour = dt.hour.toString().padLeft(2, '0');
    final String minute = dt.minute.toString().padLeft(2, '0');
    return '$day ${_monthAbbr[dt.month - 1]} ${dt.year} $hour:$minute';
  }

  /// PNG/JPEG dari base64. Rusak → dilewati, bukan menggagalkan cetak.
  static Uint8List? _decodeLogoBase64(String? base64Logo) {
    if (base64Logo == null || base64Logo.isEmpty) return null;
    try {
      final Uint8List bytes = base64Decode(base64Logo);
      return bytes.isEmpty ? null : bytes;
    } catch (e) {
      debugPrint('Logo badge bukan base64 valid, dilewati: $e');
      return null;
    }
  }

  /// Dekode → batasi ukuran → ambang hitam-putih (printer thermal biner).
  static img.Image? _prepareLogo(
    Uint8List bytes, {
    required int maxWidth,
    required int maxHeight,
  }) {
    try {
      final img.Image? decoded = img.decodeImage(bytes);
      if (decoded == null) {
        debugPrint('Logo badge tidak bisa didekode, dilewati');
        return null;
      }
      img.Image image = decoded.numChannels == 4
          ? decoded
          : decoded.convert(numChannels: 4);
      final double scale = math.min(
        maxWidth / image.width,
        maxHeight / image.height,
      );
      if (scale < 1.0 && scale > 0) {
        image = img.copyResize(
          image,
          width: math.max(1, (image.width * scale).round()),
          height: math.max(1, (image.height * scale).round()),
          interpolation: img.Interpolation.average,
        );
      }
      return _padToRasterWidth(
        img.luminanceThreshold(image).convert(numChannels: 4),
      );
    } catch (e) {
      debugPrint('Logo badge gagal disiapkan, dilewati: $e');
      return null;
    }
  }

  /// QR sebagai raster hitam-putih. Lebih besar dari batas skala → ulang sekali
  /// dengan ECC L; masih tidak muat → lempar. QR tidak pernah dipotong.
  static img.Image _qrImage(String data, int maxDots) {
    var code = QrCode.fromData(
      data: data,
      errorCorrectLevel: QrErrorCorrectLevel.M,
    );
    int modules = code.moduleCount + 8; // quiet zone 4 modul per sisi
    int? scale = qrScale(modules, maxDots);

    if (scale == null) {
      code = QrCode.fromData(
        data: data,
        errorCorrectLevel: QrErrorCorrectLevel.L,
      );
      modules = code.moduleCount + 8;
      scale = qrScale(modules, maxDots);
    }
    if (scale == null) {
      throw EscPosRenderException(
        'QR terlalu besar untuk kertas $maxDots dots (modul $modules)',
      );
    }

    final QrImage qrImage = QrImage(code);
    final int size = modules * scale;
    final img.Image image = img.Image(
      width: size,
      height: size,
      numChannels: 4,
    );
    img.fill(image, color: img.ColorRgb8(255, 255, 255));

    const int quietZone = 4;
    for (int row = 0; row < code.moduleCount; row++) {
      for (int col = 0; col < code.moduleCount; col++) {
        if (!qrImage.isDark(row, col)) continue;
        final int x = (col + quietZone) * scale;
        final int y = (row + quietZone) * scale;
        img.fillRect(
          image,
          x1: x,
          y1: y,
          x2: x + scale - 1,
          y2: y + scale - 1,
          color: img.ColorRgb8(0, 0, 0),
        );
      }
    }
    return _padToRasterWidth(image);
  }

  /// Lebar kanvas wajib kelipatan 8. Bukan preferensi: fungsi _toRasterFormat
  /// di esc_pos_utils_plus 2.0.4 menulis ke list fixed-length lewat insertAll
  /// saat width % 8 != 0, dan itu melempar "Cannot add to a fixed-length list".
  /// Padding putih di kanan = perilaku printer yang benar, bukan tambalan.
  static img.Image _padToRasterWidth(img.Image image) {
    final int remainder = image.width % 8;
    if (remainder == 0) return image;
    return img.copyExpandCanvas(
      image,
      newWidth: image.width + (8 - remainder),
      newHeight: image.height,
      backgroundColor: img.ColorRgb8(255, 255, 255),
    );
  }
}
