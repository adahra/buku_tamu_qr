import 'card_slicer.dart';

/// Satu karakter teks PDF beserta kotaknya dalam fraksi halaman (0..1),
/// origin di kiri-atas.
class CardTextGlyph {
  const CardTextGlyph({
    required this.char,
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  final String char;
  final double left;
  final double top;
  final double right;
  final double bottom;

  double get centerX => (left + right) / 2;
  double get centerY => (top + bottom) / 2;
  double get height => bottom - top;
  double get width => right - left;
}

/// Menebak nama tamu pada tiap sel kartu dari teks lapisan PDF.
///
/// Heuristik: ambil baris teks berhuruf dengan ukuran huruf terbesar di dalam
/// sel kartu (nama biasanya teks paling besar pada desain kartu).
class CardNameExtractor {
  static String? nameForCell({
    required List<CardTextGlyph> glyphs,
    required CardGrid grid,
    required int row,
    required int col,
  }) {
    if (row < 0 || col < 0 || row >= grid.rows || col >= grid.cols) return null;
    final x0 = grid.cutX[col];
    final x1 = grid.cutX[col + 1];
    final y0 = grid.cutY[row];
    final y1 = grid.cutY[row + 1];

    final inside = [
      for (final g in glyphs)
        if (g.centerX >= x0 &&
            g.centerX <= x1 &&
            g.centerY >= y0 &&
            g.centerY <= y1 &&
            g.char != '\n' &&
            g.char != '\r')
          g,
    ];
    final visible = [
      for (final g in inside)
        if (g.char.trim().isNotEmpty) g,
    ];
    if (visible.isEmpty) return null;

    final lines = _groupLines(visible);
    // Spasi dari PDF (bila ada) ditempelkan ke barisnya supaya batas kata
    // mengikuti teks asli, bukan tebakan dari celah antar-karakter.
    for (final g in inside) {
      if (g.char.trim().isNotEmpty) continue;
      for (final line in lines) {
        final top = line.map((x) => x.top).reduce((a, b) => a < b ? a : b);
        final bottom = line.map((x) => x.bottom).reduce((a, b) => a > b ? a : b);
        if (g.centerY >= top && g.centerY <= bottom) {
          line.add(g);
          break;
        }
      }
    }

    String? best;
    var bestHeight = -1.0;

    for (final line in lines) {
      final text = _lineText(line);
      if (text.isEmpty || !_hasLetter(text)) continue;
      final height = _averageHeight(line);
      if (height > bestHeight) {
        bestHeight = height;
        best = text;
      }
    }
    return best;
  }

  static List<List<CardTextGlyph>> _groupLines(List<CardTextGlyph> glyphs) {
    final sorted = [...glyphs]..sort((a, b) {
      final byTop = a.top.compareTo(b.top);
      return byTop != 0 ? byTop : a.left.compareTo(b.left);
    });
    final lines = <List<CardTextGlyph>>[];
    for (final glyph in sorted) {
      List<CardTextGlyph>? match;
      for (final line in lines) {
        final top = line.map((g) => g.top).reduce((a, b) => a < b ? a : b);
        final bottom = line.map((g) => g.bottom).reduce((a, b) => a > b ? a : b);
        final overlap =
            (bottom < glyph.bottom ? bottom : glyph.bottom) -
            (top > glyph.top ? top : glyph.top);
        final minHeight = glyph.height < (bottom - top)
            ? glyph.height
            : (bottom - top);
        if (minHeight > 0 && overlap > minHeight * 0.5) {
          match = line;
          break;
        }
      }
      if (match != null) {
        match.add(glyph);
      } else {
        lines.add([glyph]);
      }
    }
    return lines;
  }

  static String _lineText(List<CardTextGlyph> line) {
    final sorted = [...line]..sort((a, b) => a.left.compareTo(b.left));
    final visible = [
      for (final g in line)
        if (g.char.trim().isNotEmpty) g,
    ];
    final avgHeight = _averageHeight(visible);
    final buffer = StringBuffer();
    CardTextGlyph? prev;
    for (final glyph in sorted) {
      if (glyph.char.trim().isEmpty) {
        buffer.write(' ');
        prev = null;
        continue;
      }
      if (prev != null) {
        final gap = glyph.left - prev.right;
        if (gap > avgHeight * 0.2) buffer.write(' ');
      }
      buffer.write(glyph.char);
      prev = glyph;
    }
    return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static bool _hasLetter(String text) => RegExp(r'[A-Za-z\u00C0-\u024F]').hasMatch(text);

  static double _averageHeight(List<CardTextGlyph> line) {
    if (line.isEmpty) return 0;
    var total = 0.0;
    for (final glyph in line) {
      total += glyph.height;
    }
    return total / line.length;
  }
}
