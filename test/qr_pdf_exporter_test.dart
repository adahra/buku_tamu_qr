import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/models/badge_config.dart';
import 'package:hadir/core/utils/qr_pdf_exporter.dart';
import 'package:hadir/domain/models/qr_payload.dart';

/// PNG 1×1 valid untuk menguji penyematan logo.
const _onePixelPngBase64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';

void main() {
  group('buildQrPdf', () {
    test('menghasilkan PDF valid untuk 7 tamu', () async {
      final payloads = List.generate(
        7,
        (i) => QrPayload(id: 'TAMU-$i', nama: 'Tamu $i'),
      );

      final bytes = await buildQrPdf(payloads, config: const BadgeConfig());

      expect(bytes, isNotEmpty);
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });

    test(
      'slider maksimum dengan logo tetap menghasilkan PDF (tidak meluap)',
      () async {
        final bytes = await buildQrPdf(
          [QrPayload(id: 'A', nama: 'Tamu A')],
          config: const BadgeConfig(
            qrSizePercent: 0.5,
            logoBase64: _onePixelPngBase64,
          ),
        );

        expect(String.fromCharCodes(bytes.take(4)), '%PDF');
      },
    );

    test('background gambar menghasilkan PDF valid', () async {
      final bytes = await buildQrPdf(
        [QrPayload(id: 'A', nama: 'Tamu A')],
        config: const BadgeConfig(backgroundOpacity: 1.0),
        backgroundBytes: base64Decode(_onePixelPngBase64),
      );

      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });
  });

  group('buildQrPdf orientation', () {
    test('portrait menghasilkan PDF valid', () async {
      final payloads = List.generate(
        6,
        (i) => QrPayload(id: 'TAMU-$i', nama: 'Tamu $i'),
      );

      final bytes = await buildQrPdf(
        payloads,
        config: const BadgeConfig(badgeOrientation: BadgeOrientation.portrait),
      );

      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });
  });
}
