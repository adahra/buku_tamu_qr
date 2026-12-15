import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/printing/escpos_text.dart';

void main() {
  group('sanitizeToAscii', () {
    test('melipat aksen Latin', () {
      expect(sanitizeToAscii('Café'), 'Cafe');
      expect(sanitizeToAscii('Budi Setiåwan'), 'Budi Setiawan');
    });

    test('mengganti tanda kutip melengkung', () {
      expect(sanitizeToAscii('“Halo”'), '"Halo"');
      expect(sanitizeToAscii('‘satu’'), "'satu'");
    });

    test('karakter non-ASCII tak dikenal jadi tanda tanya', () {
      expect(sanitizeToAscii('日本'), '??');
    });

    test('teks ASCII dibiarkan apa adanya', () {
      expect(sanitizeToAscii('Tamu A1 - PT Maju'), 'Tamu A1 - PT Maju');
    });
  });

  group('truncateDots', () {
    test('tidak memotong bila sudah muat', () {
      expect(truncateDots('Budi', 384), 'Budi');
    });

    test('menambahkan ... dan tidak melampaui lebar dots', () {
      final String result = truncateDots('A' * 100, 384);
      expect(result.endsWith('...'), isTrue);
      expect(result.length * kFontADotsPerChar, lessThanOrEqualTo(384));
    });

    test('font B punya karakter per baris lebih banyak dari font A', () {
      expect(
        charsForDots(384, fontDotsPerChar: kFontBDotsPerChar),
        greaterThan(charsForDots(384, fontDotsPerChar: kFontADotsPerChar)),
      );
    });
  });

  group('wrapLines', () {
    test(
      'memecah teks panjang jadi maksimal 2 baris dan menandai potongan',
      () {
        final List<String> lines = wrapLines(
          'Nama Tamu Yang Sangat Panjang Sekali Sampai Tidak Muat Di Kertas',
          384,
          maxLines: 2,
        );
        expect(lines.length, 2);
        expect(lines.last.endsWith('...'), isTrue);
        for (final String line in lines) {
          expect(line.length * kFontADotsPerChar, lessThanOrEqualTo(384));
        }
      },
    );

    test('teks pendek tetap satu baris tanpa tanda potong', () {
      expect(wrapLines('Budi', 384), <String>['Budi']);
    });

    test('kata tanpa spasi yang lebih panjang dari baris tetap dipotong', () {
      final List<String> lines = wrapLines('X' * 200, 384, maxLines: 2);
      expect(lines.length, 2);
      for (final String line in lines) {
        expect(line.length * kFontADotsPerChar, lessThanOrEqualTo(384));
      }
    });
  });
}
