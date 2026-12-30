import 'package:image/image.dart' as img;

/// Grid potong dalam fraksi 0..1 terhadap halaman.
class CardGrid {
  /// Membuat grid dengan batas potong [cutX] dan [cutY].
  ///
  /// [autoDetected] bernilai `true` bila batas berasal dari deteksi tinta.
  const CardGrid({
    required this.cutX,
    required this.cutY,
    this.autoDetected = true,
  });

  /// `cols + 1` koordinat potong vertikal.
  final List<double> cutX;

  /// `rows + 1` koordinat potong horizontal.
  final List<double> cutY;

  /// Whether batas potong berasal dari deteksi tinta, bukan dari input manual.
  final bool autoDetected;

  /// Jumlah kolom kartu.
  int get cols => cutX.length - 1;

  /// Jumlah baris kartu.
  int get rows => cutY.length - 1;

  /// Membuat grid seragam dengan [cols] kolom dan [rows] baris berukuran sama.
  factory CardGrid.uniform(int cols, int rows) {
    assert(cols >= 1 && rows >= 1);
    return CardGrid(
      cutX: [for (var i = 0; i <= cols; i++) i / cols],
      cutY: [for (var i = 0; i <= rows; i++) i / rows],
      autoDetected: false,
    );
  }
}

/// Satu kartu hasil pemotongan beserta posisi selnya pada grid.
class SlicedCard {
  /// Membuat kartu hasil potong untuk sel ([row], [col]).
  const SlicedCard({required this.image, required this.row, required this.col});

  /// Gambar kartu hasil potong.
  final img.Image image;

  /// Indeks baris sel pada grid, mulai dari 0.
  final int row;

  /// Indeks kolom sel pada grid, mulai dari 0.
  final int col;
}

/// Hasil pemotongan halaman menjadi kartu-kartu.
class SliceResult {
  /// Membuat hasil pemotongan dengan daftar [items] dan jumlah sel kosong
  /// [skippedBlank].
  const SliceResult({required this.items, required this.skippedBlank});

  /// Kartu berurutan atas ke bawah, lalu kiri ke kanan.
  final List<SlicedCard> items;

  /// Jumlah sel kosong yang dilewati.
  final int skippedBlank;

  /// Gambar kartu tanpa informasi posisi sel.
  List<img.Image> get cards => [for (final item in items) item.image];
}

/// Deteksi selokan putih pada bitmap halaman, pengganti `get_drawings()` PyMuPDF.
class CardSlicer {
  static const inkThreshold = 245; // luminance < ini = tinta
  static const gutterInkTolerance = 0.005; // <= 0.5% piksel masih selokan
  static const minSegmentFraction = 0.08; // segmen tipis (header) dibuang

  /// Celah tinta lebih kecil dari ini (fraksi sisi) digabung: celah di dalam
  /// kartu bukan pemisah kartu. Selokan asli ~1.4–2.4% sisi halaman.
  static const mergeGapFraction = 0.008;
  static const minCropPixels = 10;
  static const blankSampleStep = 8;
  static const blankThreshold = 250; // rata-rata luminance > ini = kartu kosong
  static const fallbackCols = 2;
  static const fallbackRows = 5;

  static CardGrid detectGrid(img.Image page) {
    final columns = _segments(page, horizontal: false);
    final rows = _segments(page, horizontal: true);
    if (columns.length < 2 || rows.length < 2) {
      return CardGrid.uniform(fallbackCols, fallbackRows);
    }
    return CardGrid(
      cutX: _cuts(columns, page.width),
      cutY: _cuts(rows, page.height),
    );
  }

  static SliceResult slice(img.Image page, CardGrid grid) {
    final xs = [for (final f in grid.cutX) (f * page.width).round()];
    final ys = [for (final f in grid.cutY) (f * page.height).round()];
    final cards = <SlicedCard>[];
    var skipped = 0;

    for (var r = 0; r < ys.length - 1; r++) {
      for (var c = 0; c < xs.length - 1; c++) {
        final width = xs[c + 1] - xs[c];
        final height = ys[r + 1] - ys[r];
        if (width < minCropPixels || height < minCropPixels) continue;
        final crop = img.copyCrop(
          page,
          x: xs[c],
          y: ys[r],
          width: width,
          height: height,
        );
        if (_isBlank(crop)) {
          skipped++;
          continue;
        }
        cards.add(SlicedCard(image: crop, row: r, col: c));
      }
    }
    return SliceResult(items: cards, skippedBlank: skipped);
  }

  /// Aturan mirip `tool/ekstrak_gambar.py`: hanya [A-Za-z0-9_ ], spasi → `_`,
  /// kosong → `KARTU` (skrip python memakai `UNKNOWN`).
  static String sanitizePrefix(String raw) {
    final cleaned = raw
        .trim()
        .replaceAll(RegExp(r'[^A-Za-z0-9_ ]'), '')
        .trim()
        .replaceAll(' ', '_');
    return cleaned.isEmpty ? 'KARTU' : cleaned;
  }

  static List<(int, int)> _segments(
    img.Image page, {
    required bool horizontal,
  }) {
    final length = horizontal ? page.height : page.width;
    final across = horizontal ? page.width : page.height;
    final tolerance = (across * gutterInkTolerance).ceil();
    final inked = <bool>[];

    for (var i = 0; i < length; i++) {
      var count = 0;
      for (var j = 0; j < across; j++) {
        final pixel = horizontal ? page.getPixel(j, i) : page.getPixel(i, j);
        if (img.getLuminanceRgb(pixel.r, pixel.g, pixel.b) < inkThreshold) {
          count++;
          if (count > tolerance) break;
        }
      }
      inked.add(count > tolerance);
    }

    final minLength = (length * minSegmentFraction).ceil();
    final mergeGap = (length * mergeGapFraction).ceil();

    final runs = <(int, int)>[];
    var start = -1;
    for (var i = 0; i < length; i++) {
      if (inked[i]) {
        if (start < 0) start = i;
      } else if (start >= 0) {
        runs.add((start, i));
        start = -1;
      }
    }
    if (start >= 0) runs.add((start, length));

    final merged = <(int, int)>[];
    for (final run in runs) {
      if (merged.isNotEmpty && run.$1 - merged.last.$2 <= mergeGap) {
        merged[merged.length - 1] = (merged.last.$1, run.$2);
      } else {
        merged.add(run);
      }
    }

    return [
      for (final run in merged)
        if (run.$2 - run.$1 >= minLength) run,
    ];
  }

  static List<double> _cuts(List<(int, int)> segments, int dimension) {
    // Potong di awal tiap segmen tinta. Sisa selokan di kanan/bawah ikut
    // sebagai padding; segmen = kotak tinta, bukan kotak kartu presisi.
    return [
      for (final segment in segments) segment.$1 / dimension,
      segments.last.$2 / dimension,
    ];
  }

  static bool _isBlank(img.Image image) {
    var total = 0.0;
    var samples = 0;
    for (var y = 0; y < image.height; y += blankSampleStep) {
      for (var x = 0; x < image.width; x += blankSampleStep) {
        final pixel = image.getPixel(x, y);
        total += img.getLuminanceRgb(pixel.r, pixel.g, pixel.b);
        samples++;
      }
    }
    return samples == 0 || total / samples > blankThreshold;
  }

  /// Ukuran pixel halaman untuk rendering [dpi] DPI.
  /// Pakai bersama `fullWidth`/`fullHeight` di `PdfPage.render` agar output
  /// mencakup seluruh halaman, bukan hanya crop area `width`/`height`.
  static ({int width, int height}) renderSizeFor({
    required double pageWidth,
    required double pageHeight,
    required int dpi,
  }) {
    final scale = dpi / 72.0;
    return (
      width: (pageWidth * scale).round(),
      height: (pageHeight * scale).round(),
    );
  }
}
