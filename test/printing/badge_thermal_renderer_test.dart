import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/models/badge_config.dart';
import 'package:hadir/core/printing/badge_thermal_renderer.dart';
import 'package:hadir/core/printing/printer_transport.dart';
import 'package:hadir/domain/models/guest.dart';
import 'package:hadir/domain/models/qr_payload.dart';
import 'package:image/image.dart' as img;

const List<int> kInit = <int>[0x1B, 0x40];
const List<int> kRasterHeader = <int>[0x1D, 0x76, 0x30];
const List<int> kCut = <int>[0x1D, 0x56];

int indexOfSequence(List<int> haystack, List<int> needle, [int from = 0]) {
  for (int i = from; i <= haystack.length - needle.length; i++) {
    bool match = true;
    for (int j = 0; j < needle.length; j++) {
      if (haystack[i + j] != needle[j]) {
        match = false;
        break;
      }
    }
    if (match) return i;
  }
  return -1;
}

String payloadFor(String id) => QrPayload(
  id: id,
  nama: 'Budi Santoso',
  instansi: 'PT Maju Jaya',
  noMeja: 'A1',
  kehadiran: true,
).toJson();

GuestModel guest({
  String nama = 'Budi Santoso',
  String? instansi = 'PT Maju Jaya',
  String? noMeja = 'A1',
  String? qrPayload,
}) {
  final DateTime when = DateTime(2026, 12, 15, 9, 30);
  return GuestModel(
    id: 1,
    qrPayload: qrPayload ?? payloadFor('g1'),
    nama: nama,
    instansi: instansi,
    noMeja: noMeja,
    scannedAt: when,
    createdAt: when,
  );
}

final DateTime kNow = DateTime(2026, 12, 15, 9, 30);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final BadgeThermalRenderer renderer = BadgeThermalRenderer();

  test('output diawali init ESC @ dan diakhiri perintah cut', () async {
    final Uint8List bytes = await renderer.render(
      guest: guest(),
      config: const BadgeConfig(),
      now: kNow,
    );

    expect(bytes.sublist(0, 2), kInit);
    final int cutIndex = indexOfSequence(bytes, kCut);
    expect(cutIndex, greaterThan(bytes.length - 4));
    expect(indexOfSequence(bytes, kRasterHeader), greaterThan(0));
  });

  test('deterministik: input sama menghasilkan byte identik', () async {
    final Uint8List first = await renderer.render(
      guest: guest(),
      config: const BadgeConfig(),
      now: kNow,
    );
    final Uint8List second = await renderer.render(
      guest: guest(),
      config: const BadgeConfig(),
      now: kNow,
    );
    expect(first, second);
  });

  group('qrScale', () {
    test('tabel 58 mm (288 dots)', () {
      expect(BadgeThermalRenderer.qrScale(45, 288), 6);
      expect(BadgeThermalRenderer.qrScale(57, 288), 5);
      expect(BadgeThermalRenderer.qrScale(77, 288), 3);
      expect(BadgeThermalRenderer.qrScale(97, 288), 2);
      expect(BadgeThermalRenderer.qrScale(153, 288), isNull);
    });

    test('tabel 80 mm (480 dots)', () {
      expect(BadgeThermalRenderer.qrScale(57, 480), 8);
      expect(BadgeThermalRenderer.qrScale(79, 480), 6);
    });
  });

  test('nama panjang dibungkus 2 baris dan ditandai ...', () async {
    final Uint8List bytes = await renderer.render(
      guest: guest(
        nama: 'Nama Tamu Yang Sangat Panjang Sekali Sampai Tidak Muat Kertas',
      ),
      config: const BadgeConfig(),
      now: kNow,
    );
    // "..." pada byte latin1 = 2E 2E 2E
    expect(indexOfSequence(bytes, <int>[0x2E, 0x2E, 0x2E]), greaterThan(0));
  });

  test(
    '58 mm dan 80 mm menghasilkan stream berbeda, keduanya raster',
    () async {
      final Uint8List small = await renderer.render(
        guest: guest(),
        config: const BadgeConfig(),
        now: kNow,
        paper: PaperWidth.mm58,
      );
      final Uint8List large = await renderer.render(
        guest: guest(),
        config: const BadgeConfig(),
        now: kNow,
        paper: PaperWidth.mm80,
      );

      expect(indexOfSequence(small, kRasterHeader), greaterThan(0));
      expect(indexOfSequence(large, kRasterHeader), greaterThan(0));
      expect(small, isNot(large));
      expect(large.length, greaterThan(small.length));
    },
  );

  test('logo PNG menambah blok raster dibanding tanpa logo', () async {
    final Uint8List png = img.encodePng(img.Image(width: 40, height: 40));
    final Uint8List withLogo = await renderer.render(
      guest: guest(),
      config: const BadgeConfig(),
      now: kNow,
      logoBytes: png,
    );
    final Uint8List withoutLogo = await renderer.render(
      guest: guest(),
      config: const BadgeConfig(),
      now: kNow,
    );

    expect(withLogo.length, greaterThan(withoutLogo.length));
  });

  test('logo base64 rusak dilewati, tidak menggagalkan cetak', () async {
    final Uint8List broken = await renderer.render(
      guest: guest(),
      config: BadgeConfig(logoBase64: base64Encode(<int>[1, 2, 3, 4])),
      now: kNow,
    );
    final Uint8List none = await renderer.render(
      guest: guest(),
      config: const BadgeConfig(),
      now: kNow,
    );

    expect(broken, none);
  });

  test('instansi dan noMeja null tetap tercetak tanpa crash', () async {
    final Uint8List withFields = await renderer.render(
      guest: guest(),
      config: const BadgeConfig(),
      now: kNow,
    );
    final Uint8List withoutFields = await renderer.render(
      guest: guest(instansi: null, noMeja: null),
      config: const BadgeConfig(),
      now: kNow,
    );

    expect(withoutFields.length, lessThan(withFields.length));
    expect(indexOfSequence(withoutFields, kRasterHeader), greaterThan(0));
  });

  test('showQrCode false menghilangkan blok raster QR', () async {
    final Uint8List bytes = await renderer.render(
      guest: guest(),
      config: const BadgeConfig(showQrCode: false),
      now: kNow,
    );
    expect(indexOfSequence(bytes, kRasterHeader), -1);
  });

  test('payload QR 4000 karakter dilempar, bukan dipotong', () async {
    expect(
      () => renderer.render(
        guest: guest(qrPayload: payloadFor('x' * 4000)),
        config: const BadgeConfig(),
        now: kNow,
      ),
      throwsA(anything),
    );
  });
}
