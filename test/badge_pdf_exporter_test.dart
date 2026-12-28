import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/models/badge_config.dart';
import 'package:hadir/core/utils/badge_pdf_exporter.dart';
import 'package:hadir/domain/models/guest.dart';

GuestModel _guest(int i) => GuestModel(
  id: i,
  qrPayload: '{"id":"TAMU-$i","nama":"Tamu $i"}',
  nama: 'Tamu $i',
  instansi: i.isEven ? 'PT Contoh' : null,
  noMeja: 'A$i',
  kehadiran: true,
  scannedAt: DateTime(2026, 1, 1),
  createdAt: DateTime(2026, 1, 1),
);

/// PNG 1×1 valid untuk menguji penyematan logo.
const _onePixelPngBase64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';

void main() {
  group('BadgePdfExporter', () {
    test('menghasilkan PDF valid untuk 11 tamu', () async {
      final bytes = await BadgePdfExporter.generate(
        guests: List.generate(11, _guest),
        config: const BadgeConfig(),
      );

      expect(bytes, isNotEmpty);
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });

    test('menyematkan logo dari config base64 tanpa error', () async {
      final bytes = await BadgePdfExporter.generate(
        guests: List.generate(2, _guest),
        config: const BadgeConfig(logoBase64: _onePixelPngBase64),
      );

      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });

    test('logo base64 tidak valid diabaikan, PDF tetap dibuat', () async {
      final bytes = await BadgePdfExporter.generate(
        guests: [_guest(1)],
        config: const BadgeConfig(logoBase64: 'bukan-base64!!'),
      );

      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });

    test('background gambar menghasilkan PDF valid', () async {
      final bytes = await BadgePdfExporter.generate(
        guests: [_guest(1)],
        config: const BadgeConfig(backgroundOpacity: 1.0),
        backgroundBytes: base64Decode(_onePixelPngBase64),
      );

      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });
  });

  group('BadgeConfig', () {
    test('copyWith dapat menghapus logo secara eksplisit', () {
      const config = BadgeConfig(logoBase64: 'abc');
      expect(config.copyWith(logoBase64: null).logoBase64, isNull);
      expect(config.copyWith().logoBase64, 'abc');
    });

    test('menyimpan logo base64 hasil encode bytes', () {
      final encoded = base64Encode([1, 2, 3]);
      final config = const BadgeConfig().copyWith(logoBase64: encoded);
      expect(config.logoBase64, encoded);
    });

    test('showLogo aktif secara default dan dapat dimatikan', () {
      const config = BadgeConfig();
      expect(config.showLogo, isTrue);
      expect(config.copyWith(showLogo: false).showLogo, isFalse);
    });
  });

  group('BadgeConfig background', () {
    test('nilai default background', () {
      const config = BadgeConfig();
      expect(config.backgroundPreset, BadgeBackgroundPreset.none);
      expect(config.backgroundBase64, isNull);
      expect(config.backgroundOpacity, 0.25);
    });

    test('copyWith mengubah dan menghapus background', () {
      final config = const BadgeConfig().copyWith(
        backgroundPreset: BadgeBackgroundPreset.batik,
        backgroundBase64: 'abc',
        backgroundOpacity: 0.6,
      );
      expect(config.backgroundPreset, BadgeBackgroundPreset.batik);
      expect(config.backgroundBase64, 'abc');
      expect(config.backgroundOpacity, 0.6);
      expect(config.copyWith(backgroundBase64: null).backgroundBase64, isNull);
    });
  });

  group('BadgeConfig orientation', () {
    test('default orientation adalah landscape', () {
      const config = BadgeConfig();
      expect(config.badgeOrientation, BadgeOrientation.landscape);
    });

    test('portrait menghasilkan PDF valid', () async {
      final bytes = await BadgePdfExporter.generate(
        guests: List.generate(6, _guest),
        config: const BadgeConfig(badgeOrientation: BadgeOrientation.portrait),
      );

      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });
  });
}
