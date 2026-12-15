import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/utils/card_slicer.dart';
import 'package:image/image.dart' as img;

const _pageWidth = 200;
const _pageHeight = 500;
const _cardWidth = 80;
const _cardHeight = 80;

/// Halaman putih dengan kotak gelap 2 kolom x 5 baris; gutter 20 px.
img.Image _page({Set<int> blankSlot = const {}}) {
  final page = img.Image(width: _pageWidth, height: _pageHeight);
  img.fill(page, color: img.ColorRgb8(255, 255, 255));
  var slot = 0;
  for (var r = 0; r < 5; r++) {
    for (var c = 0; c < 2; c++) {
      if (!blankSlot.contains(slot)) {
        img.fillRect(
          page,
          x1: 10 + c * (_cardWidth + 20),
          y1: 10 + r * (_cardHeight + 20),
          x2: 10 + c * (_cardWidth + 20) + _cardWidth - 1,
          y2: 10 + r * (_cardHeight + 20) + _cardHeight - 1,
          color: img.ColorRgb8(20, 20, 20),
        );
      }
      slot++;
    }
  }
  return page;
}

/// Kartu dengan dua blok isi dan celah putih 1 px di dalamnya (seperti badge
/// nyata: teks di kiri, QR di kanan).
img.Image _splitPage() {
  final page = img.Image(width: _pageWidth, height: _pageHeight);
  img.fill(page, color: img.ColorRgb8(255, 255, 255));
  for (var r = 0; r < 5; r++) {
    for (var c = 0; c < 2; c++) {
      final x = 10 + c * (_cardWidth + 20);
      final y = 10 + r * (_cardHeight + 20);
      img.fillRect(
        page,
        x1: x,
        y1: y,
        x2: x + 38,
        y2: y + _cardHeight - 1,
        color: img.ColorRgb8(20, 20, 20),
      );
      img.fillRect(
        page,
        x1: x + 40,
        y1: y,
        x2: x + _cardWidth - 1,
        y2: y + _cardHeight - 1,
        color: img.ColorRgb8(20, 20, 20),
      );
    }
  }
  return page;
}

void main() {
  group('detectGrid', () {
    test('menemukan 2 kolom x 5 baris', () {
      final grid = CardSlicer.detectGrid(_page());
      expect(grid.cols, 2);
      expect(grid.rows, 5);
      expect(grid.autoDetected, isTrue);
    });

    test('fallback 2x5 saat halaman penuh tinta', () {
      final page = img.Image(width: _pageWidth, height: _pageHeight);
      img.fill(page, color: img.ColorRgb8(0, 0, 0));
      final grid = CardSlicer.detectGrid(page);
      expect(grid.cols, 2);
      expect(grid.rows, 5);
      expect(grid.autoDetected, isFalse);
    });

    test('tinta 1 piksel di gutter tidak memutus deteksi', () {
      final page = _page();
      page.setPixelRgb(100, 250, 0, 0, 0);
      expect(CardSlicer.detectGrid(page).cols, 2);
    });

    test('celah putih di dalam kartu tidak dianggap kolom baru', () {
      final grid = CardSlicer.detectGrid(_splitPage());
      expect(grid.cols, 2);
      expect(grid.rows, 5);
    });

    test('posisi potong mengikuti batas tinta', () {
      final grid = CardSlicer.detectGrid(_page());
      expect(grid.cutX[0], closeTo(0.05, 0.01));
      expect(grid.cutX[1], closeTo(0.55, 0.01));
      expect(grid.cutX[2], closeTo(0.95, 0.01));
    });

    test('segmen header tipis dibuang', () {
      final page = _page();
      img.fillRect(
        page,
        x1: 0,
        y1: 497,
        x2: _pageWidth - 1,
        y2: 499,
        color: img.ColorRgb8(30, 30, 30),
      );
      final grid = CardSlicer.detectGrid(page);
      expect(grid.rows, 5);
    });
  });

  group('slice', () {
    test('memotong semua kartu urut atas ke bawah lalu kiri ke kanan', () {
      final page = _page();
      var slot = 0;
      for (var r = 0; r < 5; r++) {
        for (var c = 0; c < 2; c++) {
          img.fillRect(
            page,
            x1: 10 + c * (_cardWidth + 20),
            y1: 10 + r * (_cardHeight + 20),
            x2: 10 + c * (_cardWidth + 20) + _cardWidth - 1,
            y2: 10 + r * (_cardHeight + 20) + _cardHeight - 1,
            color: img.ColorRgb8(20 + slot * 4, 20, 20),
          );
          slot++;
        }
      }

      final result = CardSlicer.slice(page, CardSlicer.detectGrid(page));
      expect(result.cards.length, 10);
      expect(result.skippedBlank, 0);
      final reds = [
        for (final card in result.cards) card.getPixel(0, 0).r.toInt(),
      ];
      expect(reds, [for (var i = 0; i < 10; i++) 20 + i * 4]);
    });

    test('sel kosong dilewati', () {
      final page = _page(blankSlot: const {2});
      final result = CardSlicer.slice(page, CardSlicer.detectGrid(page));
      expect(result.cards.length, 9);
      expect(result.skippedBlank, 1);
    });

    test('grid manual yang tidak cocok tidak membuat crash', () {
      final result = CardSlicer.slice(_page(), CardGrid.uniform(3, 5));
      expect(result.cards.length, lessThanOrEqualTo(15));
      expect(result.skippedBlank, greaterThanOrEqualTo(0));
    });

    test('grid seragam manual dipakai apa adanya', () {
      final grid = CardGrid.uniform(1, 2);
      expect(grid.cutX, [0.0, 1.0]);
      expect(grid.cutY, [0.0, 0.5, 1.0]);
      expect(grid.autoDetected, isFalse);
    });
  });

  group('sanitizePrefix', () {
    test('hanya menyisakan huruf, angka, spasi, garis bawah', () {
      expect(
        CardSlicer.sanitizePrefix('Tutup Tahun 2026/2027'),
        'Tutup_Tahun_20262027',
      );
    });

    test('spasi berlebih dipertahankan sebagai garis bawah ganda', () {
      expect(CardSlicer.sanitizePrefix(' a  b '), 'a__b');
    });

    test('kosong menjadi KARTU', () {
      expect(CardSlicer.sanitizePrefix('  /// '), 'KARTU');
    });
  });
}
