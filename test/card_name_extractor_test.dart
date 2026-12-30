import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/utils/card_name_extractor.dart';
import 'package:hadir/core/utils/card_slicer.dart';

/// Glyph dummy dari sebuah string pada baris y (fraksi), tinggi huruf h.
List<CardTextGlyph> _line(
  String text, {
  required double y,
  required double height,
  double startX = 0.05,
  double charWidth = 0.02,
}) {
  return [
    for (var i = 0; i < text.length; i++)
      CardTextGlyph(
        char: text[i],
        left: startX + i * charWidth,
        right: startX + (i + 1) * charWidth,
        top: y,
        bottom: y + height,
      ),
  ];
}

void main() {
  final grid = CardGrid.uniform(2, 2);

  test('memilih teks terbesar berhuruf di sel', () {
    final glyphs = [
      ..._line('TAMU UNDANGAN', y: 0.05, height: 0.01),
      ..._line('Budi Santoso', y: 0.10, height: 0.03),
      ..._line('Meja 12', y: 0.18, height: 0.015),
      ..._line('Siti Aminah', y: 0.60, height: 0.03),
    ];
    expect(
      CardNameExtractor.nameForCell(
        glyphs: glyphs,
        grid: grid,
        row: 0,
        col: 0,
      ),
      'Budi Santoso',
    );
    expect(
      CardNameExtractor.nameForCell(
        glyphs: glyphs,
        grid: grid,
        row: 1,
        col: 0,
      ),
      'Siti Aminah',
    );
  });

  test('menggabungkan glyph satu baris dan mengabaikan angka saja', () {
    final glyphs = [
      ..._line('Andi', y: 0.02, height: 0.02),
      ..._line('Wijaya', y: 0.02, height: 0.02, startX: 0.2),
      ..._line('2026', y: 0.10, height: 0.05),
    ];
    expect(
      CardNameExtractor.nameForCell(glyphs: glyphs, grid: grid, row: 0, col: 0),
      'Andi Wijaya',
    );
  });

  test('memakai spasi dari PDF apa adanya tanpa sisipan ekstra', () {
    final glyphs = _line('NIKEN WIDYASTUTI', y: 0.05, height: 0.03);
    expect(
      CardNameExtractor.nameForCell(glyphs: glyphs, grid: grid, row: 0, col: 0),
      'NIKEN WIDYASTUTI',
    );
  });

  test('celah lebar di dalam kata tidak menjadi spasi', () {
    // SIMULASI hasil fragmentasi PDF: 'FAIRUS' terpecah 'FAI' + 'RUS' dengan
    // celah kecil; tetap harus terbaca satu kata.
    final faI = _line('FAI', y: 0.05, height: 0.03, charWidth: 0.015);
    final rus = _line(
      'RUS',
      y: 0.05,
      height: 0.03,
      startX: 0.05 + 3 * 0.015 + 0.001,
      charWidth: 0.015,
    );
    expect(
      CardNameExtractor.nameForCell(
        glyphs: [...faI, ...rus],
        grid: grid,
        row: 0,
        col: 0,
      ),
      'FAIRUS',
    );
  });

  test('mengembalikan null untuk sel kosong', () {
    expect(
      CardNameExtractor.nameForCell(
        glyphs: _line('Budi', y: 0.05, height: 0.02),
        grid: grid,
        row: 1,
        col: 1,
      ),
      isNull,
    );
  });
}
