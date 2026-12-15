# Menu Alat (Konversi CSV + Ekstraksi Kartu PDF) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use forge-anything:subagent-driven-development (recommended) or forge-anything:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Menambahkan menu **Lainnya → Alat** berisi konversi CSV (seating/generik → CSV impor Hadir) dan ekstraksi gambar kartu dari PDF, seluruhnya offline di perangkat.

**Architecture:** Dua util murni (`CsvConverter`, `CardSlicer`) memegang semua logika yang bisa diuji tanpa plugin; tiga layar tipis (`ToolsScreen`, `CsvConvertScreen`, `PdfCardExtractScreen`) memegang I/O lewat `FileService`, `pdfrx` (render PDF) dan `flutter_file_dialog` (SAF). Rute `/tools`, `/tools/csv-convert`, `/tools/pdf-extract` mengikuti pola rute non-shell yang sudah ada.

**Tech Stack:** Flutter 3.50 · Dart 3.14 · `csv` · `image` · `pdfrx` (pdfium) · `flutter_file_dialog` (SAF) · `file_picker` · `share_plus` · `go_router` · `flutter_riverpod`.

**Spec:** `docs/specs/2026-12-15-tools-menu-design.md`

**Status eksekusi (2026-12-16):** task 1–8 selesai, tiap task lewat review spec + kualitas. Deviasi yang sudah dibukukan: `CardSlicer` butuh merge-gap celah tinta (`76d381e`), `_cuts` memotong di awal segmen, `CsvConverter.detect` memakai gate header sparse (`bea91db`), mapping `kehadiran` ditambahkan ke mode generik. Gerbang terakhir: `dart format` bersih, `flutter analyze` 54 info baseline (0 error/warning), `flutter test` 236 lulus, `flutter build apk --debug` ✓ (AGP dinaikkan ke 9.1.1). **Belum terverifikasi — butuh perangkat:** render PDF→176 JPG, dialog SAF, share sheet multi-JPG, tombol Batal saat memotong.

---

## File Structure

| Berkas | Aksi | Tanggung jawab |
|---|---|---|
| `pubspec.yaml` | Modify | + `pdfrx`, + `flutter_file_dialog` |
| `lib/main.dart` | Modify | `await pdfrxFlutterInitialize()` sebelum `runApp` |
| `lib/core/utils/csv_converter.dart` | Create | Deteksi format, konversi seating/generik, encode |
| `lib/core/utils/card_slicer.dart` | Create | Deteksi grid dari bitmap, crop, blank check, sanitasi prefix |
| `lib/core/services/file_service.dart` | Modify | + `createDir`, `toolsDir` |
| `lib/core/constants/app_strings.dart` | Modify | String UI menu alat |
| `lib/presentation/screens/tools_screen.dart` | Create | Indeks 2 sub-menu |
| `lib/presentation/screens/csv_convert_screen.dart` | Create | Alur konversi CSV |
| `lib/presentation/screens/pdf_card_extract_screen.dart` | Create | Alur ekstraksi kartu |
| `lib/core/router/app_router.dart` | Modify | + 3 rute |
| `lib/presentation/screens/more_screen.dart` | Modify | + 1 `ListTile` Alat |
| `test/csv_converter_test.dart` | Create | Tes util CSV |
| `test/card_slicer_test.dart` | Create | Tes util image |
| `test/file_service_tools_test.dart` | Create | Tes `createDir` |
| `test/tools_screen_test.dart` | Create | Tes navigasi indeks |
| `README.md`, `AGENTS.md` | Modify | Dokumentasi |

Semua perintah dijalankan dari root repo. Kunci test dipakai apa adanya:
`--dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn`

---

### Task 1: Dependency + inisialisasi pdfrx

**Files:**
- Modify: `pubspec.yaml:13-33` (blok `dependencies`)
- Modify: `lib/main.dart:1-10`

- [ ] **Step 1: Tambah dependency**

```bash
flutter pub add pdfrx:^3.7.0 flutter_file_dialog:^3.3.6
```

Expected: `pubspec.yaml` memuat `pdfrx: ^3.7.0` dan `flutter_file_dialog: ^3.3.6`; `flutter pub get` sukses.

- [ ] **Step 2: Panggil inisialisasi pdfrx di `main`**

`lib/main.dart` baris 1-10 menjadi:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pdfrx/pdfrx.dart';

import 'core/router/app_router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await pdfrxFlutterInitialize();
  await initializeDateFormatting('id_ID', null);
  runApp(const ProviderScope(child: MyApp()));
}
```

- [ ] **Step 3: Verifikasi kompilasi**

Run: `flutter analyze`
Expected: `No issues found!`

- [ ] **Step 4: Commit**

```bash
git add pubspec.yaml pubspec.lock lib/main.dart
git commit -m "chore(tools): tambah pdfrx + flutter_file_dialog, init pdfrx di main"
```

---

### Task 2: `CsvConverter` (TDD)

**Files:**
- Create: `test/csv_converter_test.dart`
- Create: `lib/core/utils/csv_converter.dart`

- [ ] **Step 1: Tulis tes yang gagal**

`test/csv_converter_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/utils/csv_converter.dart';

const _seating = [
  ['MEJA 1', '', '', '', 'MEJA 2', '', '', ''],
  ['1', 'RINA SUSILOWATI', 'COMPUTA', '', '1', 'ANDREW SUTJIPTA', 'OWNER', ''],
  ['2', 'SEPTAMIA SOFIA', 'TOV', '', '', '', '', ''],
  ['', '', '', '', '', '', '', ''],
  ['MEJA 12', '', '', ''],
  ['1', 'NOLAN', 'OWNER', ''],
];

void main() {
  group('detect', () {
    test('mengenali format seating', () {
      expect(CsvConverter.detect(_seating), CsvFormat.seating);
    });

    test('format lain dianggap generik', () {
      expect(
        CsvConverter.detect([
          ['id', 'nama'],
          ['1', 'Budi'],
        ]),
        CsvFormat.generic,
      );
    });
  });

  group('convertSeating', () {
    test('menghasilkan header keluaran impor', () {
      final out = CsvConverter.convertSeating(_seating);
      expect(out.first, ['id', 'nama', 'instansi', 'noMeja', 'kehadiran']);
    });

    test('memetakan id, nama, instansi, meja, kehadiran', () {
      final out = CsvConverter.convertSeating(_seating);
      expect(out[1], ['MEJA1L1', 'RINA SUSILOWATI', 'COMPUTA', 'MEJA 1', 'Tidak']);
      expect(out[2], ['MEJA2L1', 'ANDREW SUTJIPTA', 'OWNER', 'MEJA 2', 'Tidak']);
      expect(out[3], ['MEJA1L2', 'SEPTAMIA SOFIA', 'TOV', 'MEJA 1', 'Tidak']);
    });

    test('baris kosong memutus blok, header MEJA berikutnya mulai blok baru', () {
      final out = CsvConverter.convertSeating(_seating);
      expect(out.length, 5);
      expect(out[4], ['MEJA12M1', 'NOLAN', 'OWNER', 'MEJA 12', 'Tidak']);
    });

    test('sel tanpa no urut atau nama dilewati', () {
      final out = CsvConverter.convertSeating([
        ['MEJA 3', '', '', '', 'MEJA 4'],
        ['1', 'ADA', 'X', '', '', 'TANPA NOMOR', 'Y'],
      ]);
      expect(out.length, 2);
      expect(out[1][0], 'MEJA3L1');
    });
  });

  group('positionForMeja', () {
    test('L untuk meja 1-10, M 11-20, R di atas 20', () {
      expect(CsvConverter.positionForMeja(1), 'L');
      expect(CsvConverter.positionForMeja(10), 'L');
      expect(CsvConverter.positionForMeja(11), 'M');
      expect(CsvConverter.positionForMeja(20), 'M');
      expect(CsvConverter.positionForMeja(21), 'R');
    });
  });

  group('convertGeneric', () {
    test('memetakan kolom dan membuat id berurutan', () {
      final out = CsvConverter.convertGeneric(
        [
          ['nama', 'instansi', 'noMeja'],
          ['Budi', 'PT ABC', 'A1'],
          ['Siti', '', ''],
          ['', 'kosong', ''],
        ],
        const ColumnMapping(nama: 0, instansi: 1, noMeja: 2),
      );
      expect(out.first, ['id', 'nama', 'instansi', 'noMeja', 'kehadiran']);
      expect(out[1], ['TAMU-001', 'Budi', 'PT ABC', 'A1', '']);
      expect(out[2], ['TAMU-002', 'Siti', '', '', '']);
      expect(out.length, 3);
    });

    test('prefix id bisa diubah', () {
      final out = CsvConverter.convertGeneric(
        [
          ['nama'],
          ['Budi'],
        ],
        const ColumnMapping(nama: 0, idPrefix: 'ACARA-'),
      );
      expect(out[1][0], 'ACARA-001');
    });
  });
}
```

- [ ] **Step 2: Jalankan, pastikan gagal**

Run: `flutter test test/csv_converter_test.dart --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn`
Expected: FAIL — `Error: Couldn't resolve the package 'hadir' ... csv_converter.dart`.

- [ ] **Step 3: Implementasi minimal**

`lib/core/utils/csv_converter.dart`:

```dart
import 'package:csv/csv.dart';

/// Format berkas CSV sumber.
enum CsvFormat { seating, generic }

/// Pemetaan kolom sumber untuk [CsvFormat.generic].
class ColumnMapping {
  const ColumnMapping({
    required this.nama,
    this.instansi,
    this.noMeja,
    this.kehadiran,
    this.idPrefix = 'TAMU-',
  });

  final int nama;
  final int? instansi;
  final int? noMeja;
  final int? kehadiran;
  final String idPrefix;
}

/// Port dari `tool/convert_seating_to_import.dart`.
class CsvConverter {
  static const headerRow = ['id', 'nama', 'instansi', 'noMeja', 'kehadiran'];
  static const cellsPerMeja = 4;

  static final _csv = Csv();

  static List<List<String>> decode(String content) {
    final rows = _csv.decode(content);
    return [
      for (final row in rows)
        [for (final cell in row) cell?.toString().trim() ?? ''],
    ];
  }

  static String encode(List<List<String>> rows) => _csv.encode(rows);

  static CsvFormat detect(List<List<String>> rows) {
    for (final row in rows) {
      if (row.any((cell) => _mejaOf(cell) != null)) return CsvFormat.seating;
    }
    return CsvFormat.generic;
  }

  static List<List<String>> convertSeating(List<List<String>> rows) {
    final out = <List<String>>[headerRow];

    for (var i = 0; i < rows.length; i++) {
      final row = rows[i];
      final mejas = <int>[];
      for (var j = 0; j < row.length; j += cellsPerMeja) {
        final meja = _mejaOf(row[j]);
        if (meja != null) mejas.add(meja);
      }
      if (mejas.isEmpty) continue;

      var dataRow = i + 1;
      while (dataRow < rows.length) {
        final drow = rows[dataRow];
        if (drow.isEmpty || drow.every((cell) => cell.isEmpty)) break;
        if (drow.first.startsWith('MEJA')) break;

        for (var m = 0; m < mejas.length; m++) {
          final base = m * cellsPerMeja;
          if (base + 2 >= drow.length) continue;

          final rowNum = int.tryParse(drow[base]);
          final nama = drow[base + 1];
          if (rowNum == null || nama.isEmpty) continue;

          final meja = mejas[m];
          out.add([
            'MEJA$meja${positionForMeja(meja)}$rowNum',
            nama,
            drow[base + 2],
            'MEJA $meja',
            'Tidak',
          ]);
        }
        dataRow++;
      }
    }

    return out;
  }

  static List<List<String>> convertGeneric(
    List<List<String>> rows,
    ColumnMapping mapping,
  ) {
    final out = <List<String>>[headerRow];
    if (rows.isEmpty) return out;

    var counter = 0;
    for (final row in rows.skip(1)) {
      final nama = _cell(row, mapping.nama);
      if (nama.isEmpty) continue;
      counter++;
      out.add([
        '${mapping.idPrefix}${counter.toString().padLeft(3, '0')}',
        nama,
        _cell(row, mapping.instansi),
        _cell(row, mapping.noMeja),
        _cell(row, mapping.kehadiran),
      ]);
    }
    return out;
  }

  /// L untuk meja 1-10, M 11-20, R di atas 20.
  static String positionForMeja(int meja) {
    if (meja <= 10) return 'L';
    if (meja <= 20) return 'M';
    return 'R';
  }

  static String _cell(List<String> row, int? index) {
    if (index == null || index < 0 || index >= row.length) return '';
    return row[index];
  }

  static int? _mejaOf(String cell) {
    if (!cell.startsWith('MEJA ')) return null;
    return int.tryParse(cell.substring(5).trim());
  }
}
```

- [ ] **Step 4: Jalankan, pastikan lulus**

Run: `flutter test test/csv_converter_test.dart --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn`
Expected: `All tests passed!` (9 tes)

- [ ] **Step 5: Cocokkan dengan keluaran skrip lama**

Run:
```bash
flutter test test/csv_converter_test.dart --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn
dart run tool/convert_seating_to_import.dart 2>/dev/null | tail -1
head -3 tool/import_ready.csv
```
Expected: format baris keluaran tes sama dengan `tool/import_ready.csv` (`MEJA1L1,RINA SUSILOWATI,COMPUTA,MEJA 1,Tidak`).

- [ ] **Step 6: Commit**

```bash
git add test/csv_converter_test.dart lib/core/utils/csv_converter.dart
git commit -m "feat(tools): CsvConverter — deteksi seating + konversi ke CSV impor"
```

---

### Task 3: `CardSlicer` (TDD)

> **Catatan (setelah review data nyata):** kode di bawah adalah versi awal. Implementasi final menambah penggabungan run tinta yang dipisah celah kecil sebelum filter segmen — tanpa itu, celah putih 1–4 px di dalam kartu badge membuat grid terdeteksi 3–5 kolom (240 crop untuk 175 kartu). Aturan final: `mergeGapFraction = 0.008` (fraksi sisi), konstanta `minCropPixels = 10`, `blankSampleStep = 8`, dan `_cuts` memotong di awal tiap segmen tinta (selokan kanan/bawah jadi padding). Sumber kebenaran: `lib/core/utils/card_slicer.dart` pada commit `76d381e`.

**Files:**
- Create: `test/card_slicer_test.dart`
- Create: `lib/core/utils/card_slicer.dart`

- [ ] **Step 1: Tulis tes yang gagal**

`test/card_slicer_test.dart`:

```dart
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
      img.setPixelRgb(page, 100, 250, 0, 0, 0);
      expect(CardSlicer.detectGrid(page).cols, 2);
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
      final reds = [for (final card in result.cards) card.getPixel(0, 0).r.toInt()];
      expect(reds, [for (var i = 0; i < 10; i++) 20 + i * 4]);
    });

    test('sel kosong dilewati', () {
      final page = _page(blankSlot: const {2});
      final result = CardSlicer.slice(page, CardSlicer.detectGrid(page));
      expect(result.cards.length, 9);
      expect(result.skippedBlank, 1);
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
      expect(CardSlicer.sanitizePrefix('Tutup Tahun 2026/2027'), 'Tutup_Tahun_20262027');
    });

    test('kosong menjadi KARTU', () {
      expect(CardSlicer.sanitizePrefix('  /// '), 'KARTU');
    });
  });
}
```

- [ ] **Step 2: Jalankan, pastikan gagal**

Run: `flutter test test/card_slicer_test.dart --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn`
Expected: FAIL — `card_slicer.dart` tidak ditemukan.

- [ ] **Step 3: Implementasi**

`lib/core/utils/card_slicer.dart`:

```dart
import 'package:image/image.dart' as img;

/// Grid potong dalam fraksi 0..1 terhadap halaman.
class CardGrid {
  const CardGrid({
    required this.cutX,
    required this.cutY,
    this.autoDetected = true,
  });

  /// `cols + 1` koordinat potong vertikal.
  final List<double> cutX;

  /// `rows + 1` koordinat potong horizontal.
  final List<double> cutY;

  final bool autoDetected;

  int get cols => cutX.length - 1;
  int get rows => cutY.length - 1;

  factory CardGrid.uniform(int cols, int rows) {
    assert(cols >= 1 && rows >= 1);
    return CardGrid(
      cutX: [for (var i = 0; i <= cols; i++) i / cols],
      cutY: [for (var i = 0; i <= rows; i++) i / rows],
      autoDetected: false,
    );
  }
}

class SliceResult {
  const SliceResult({required this.cards, required this.skippedBlank});

  /// Urutan: atas ke bawah, lalu kiri ke kanan.
  final List<img.Image> cards;
  final int skippedBlank;
}

/// Deteksi selokan putih pada bitmap halaman, pengganti `get_drawings()` PyMuPDF.
class CardSlicer {
  static const inkThreshold = 245; // luminance < ini = tinta
  static const gutterInkTolerance = 0.005; // <= 0.5% piksel masih selokan
  static const minSegmentFraction = 0.08; // segmen tipis (header) dibuang
  static const blankThreshold = 250; // rasterata > ini = kartu kosong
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
    final cards = <img.Image>[];
    var skipped = 0;

    for (var r = 0; r < ys.length - 1; r++) {
      for (var c = 0; c < xs.length - 1; c++) {
        final width = xs[c + 1] - xs[c];
        final height = ys[r + 1] - ys[r];
        if (width < 10 || height < 10) continue;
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
        cards.add(crop);
      }
    }
    return SliceResult(cards: cards, skippedBlank: skipped);
  }

  /// Aturan nama berkas sama dengan `tool/ekstrak_gambar.py`.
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
    final segments = <(int, int)>[];
    var start = -1;
    for (var i = 0; i < length; i++) {
      if (inked[i]) {
        if (start < 0) start = i;
      } else if (start >= 0) {
        if (i - start >= minLength) segments.add((start, i));
        start = -1;
      }
    }
    if (start >= 0 && length - start >= minLength) {
      segments.add((start, length));
    }
    return segments;
  }

  /// Potong di tepi awal tiap segmen tinta; selokan sesudah kartu ikut
  /// sebagai padding (seperti padding 2 pt pada skrip PyMuPDF).
  static List<double> _cuts(List<(int, int)> segments, int dimension) {
    return [
      for (final segment in segments) segment.$1 / dimension,
      segments.last.$2 / dimension,
    ];
  }

  static bool _isBlank(img.Image image) {
    var total = 0.0;
    var samples = 0;
    const step = 8;
    for (var y = 0; y < image.height; y += step) {
      for (var x = 0; x < image.width; x += step) {
        final pixel = image.getPixel(x, y);
        total += img.getLuminanceRgb(pixel.r, pixel.g, pixel.b);
        samples++;
      }
    }
    return samples == 0 || total / samples > blankThreshold;
  }
}
```

- [ ] **Step 4: Jalankan, pastikan lulus**

Run: `flutter test test/card_slicer_test.dart --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn`
Expected: `All tests passed!` (9 tes)

- [ ] **Step 5: Commit**

```bash
git add test/card_slicer_test.dart lib/core/utils/card_slicer.dart
git commit -m "feat(tools): CardSlicer — deteksi selokan, crop kartu, sanitasi prefix"
```

---

### Task 4: `FileService.createDir` + `toolsDir`

**Files:**
- Modify: `lib/core/services/file_service.dart`
- Test: `test/file_service_tools_test.dart`

- [ ] **Step 1: Tulis tes yang gagal**

`test/file_service_tools_test.dart`:

```dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/services/file_service.dart';
import 'package:path/path.dart' as p;

void main() {
  test('createDir membuat folder baru', () async {
    const service = FileService();
    final base = Directory.systemTemp.createTempSync('hadir_tools_');
    addTearDown(() => base.deleteSync(recursive: true));

    final target = p.join(base.path, 'Hadir', 'alat');
    final result = await service.createDir(target);

    expect(result, target);
    expect(Directory(target).existsSync(), isTrue);
  });
}
```

- [ ] **Step 2: Jalankan, pastikan gagal**

Run: `flutter test test/file_service_tools_test.dart --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn`
Expected: FAIL — `The method 'createDir' isn't defined for the class 'FileService'`.

- [ ] **Step 3: Implementasi**

`lib/core/services/file_service.dart` — tambah import dan dua method:

```dart
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Wraps [dart:io] file operations so UI layers stay platform-agnostic.
class FileService {
  const FileService();

  /// Folder kerja menu Alat. [dirName] opsional untuk sub-folder per ekspor.
  Future<String> toolsDir({String? dirName}) async {
    final base = await getApplicationDocumentsDirectory();
    final path = p.join(base.path, 'Hadir', 'alat', ?dirName);
    return await createDir(path) ?? path;
  }

  Future<String?> createDir(String path) async {
    try {
      await Directory(path).create(recursive: true);
      return path;
    } catch (e) {
      debugPrint('FileService.createDir error: $e');
      return null;
    }
  }

  Future<bool> exists(String path) async {
    return await File(path).exists();
  }
  // ... method lama tidak berubah
}
```

- [ ] **Step 4: Jalankan tes + analyze**

Run: `flutter test test/file_service_tools_test.dart --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn`
Expected: `All tests passed!`

Run: `flutter analyze`
Expected: `No issues found!`

- [ ] **Step 5: Commit**

```bash
git add lib/core/services/file_service.dart test/file_service_tools_test.dart
git commit -m "feat(tools): FileService toolsDir + createDir"
```

---

### Task 5: Rute `/tools` + layar indeks + entri di menu Lainnya

**Files:**
- Modify: `lib/core/constants/app_strings.dart` (tambah blok "Menu Alat")
- Create: `lib/presentation/screens/tools_screen.dart`
- Modify: `lib/core/router/app_router.dart:125-130` (setelah `/printer`)
- Modify: `lib/presentation/screens/more_screen.dart` (setelah kartu printer, sebelum header Bantuan)
- Test: `test/tools_screen_test.dart`

- [ ] **Step 1: Tulis tes yang gagal**

`test/tools_screen_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hadir/core/constants/app_strings.dart';
import 'package:hadir/presentation/screens/tools_screen.dart';

void main() {
  GoRouter buildRouter() => GoRouter(
    initialLocation: '/tools',
    routes: [
      GoRoute(path: '/tools', builder: (_, _) => const ToolsScreen()),
      GoRoute(
        path: '/tools/csv-convert',
        builder: (_, _) => const Scaffold(body: Text('csv-page')),
      ),
      GoRoute(
        path: '/tools/pdf-extract',
        builder: (_, _) => const Scaffold(body: Text('pdf-page')),
      ),
    ],
  );

  testWidgets('menampilkan dua sub-menu', (tester) async {
    await tester.pumpWidget(MaterialApp.router(routerConfig: buildRouter()));
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.toolsCsvTitle), findsOneWidget);
    expect(find.text(AppStrings.toolsPdfTitle), findsOneWidget);
  });

  testWidgets('membuka konversi CSV', (tester) async {
    await tester.pumpWidget(MaterialApp.router(routerConfig: buildRouter()));
    await tester.pumpAndSettle();

    await tester.tap(find.text(AppStrings.toolsCsvTitle));
    await tester.pumpAndSettle();

    expect(find.text('csv-page'), findsOneWidget);
  });
}
```

- [ ] **Step 2: Jalankan, pastikan gagal**

Run: `flutter test test/tools_screen_test.dart --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn`
Expected: FAIL — `tools_screen.dart` tidak ada.

- [ ] **Step 3: Tambah string UI**

Di `lib/core/constants/app_strings.dart`, sebelum blok `// Backup & Restore` (baris ~153):

```dart
  // Menu Alat
  static const toolsTitle = 'Alat';
  static const toolsSubtitle = 'Konversi CSV & ekstrak gambar kartu';
  static const toolsCsvTitle = 'Konversi CSV';
  static const toolsCsvSubtitle = 'Daftar tempat duduk / CSV lain → CSV impor';
  static const toolsPdfTitle = 'Ekstrak Gambar Kartu';
  static const toolsPdfSubtitle = 'Potong PDF kartu menjadi JPG per kartu';
```

- [ ] **Step 4: Buat `ToolsScreen`**

`lib/presentation/screens/tools_screen.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hadir/core/constants/app_strings.dart';

class ToolsScreen extends StatelessWidget {
  const ToolsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.toolsTitle),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.swap_horiz),
              title: const Text(AppStrings.toolsCsvTitle),
              subtitle: const Text(AppStrings.toolsCsvSubtitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/tools/csv-convert'),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.grid_view_outlined),
              title: const Text(AppStrings.toolsPdfTitle),
              subtitle: const Text(AppStrings.toolsPdfSubtitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/tools/pdf-extract'),
            ),
          ),
        ],
      ),
    );
  }
}
```

- [ ] **Step 5: Daftarkan rute**

Di `lib/core/router/app_router.dart`, setelah blok `/printer` (baris ~125-130), tambah:

```dart
      GoRoute(
        path: '/tools',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const ToolsScreen(),
      ),
```

dan import `package:hadir/presentation/screens/tools_screen.dart`.

- [ ] **Step 6: Entri di menu Lainnya**

Di `lib/presentation/screens/more_screen.dart`, setelah `Card` printer dan sebelum header Bantuan, tambah:

```dart
              const SizedBox(height: 24),
              _buildSectionHeader(context, AppStrings.toolsTitle),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.handyman_outlined),
                  title: const Text(AppStrings.toolsTitle),
                  subtitle: const Text(AppStrings.toolsSubtitle),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/tools'),
                ),
              ),
```

- [ ] **Step 7: Jalankan tes + analyze**

Run: `flutter test test/tools_screen_test.dart --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn`
Expected: `All tests passed!` (2 tes)

Run: `flutter analyze`
Expected: `No issues found!`

- [ ] **Step 8: Commit**

```bash
git add lib/core/constants/app_strings.dart lib/presentation/screens/tools_screen.dart \
  lib/core/router/app_router.dart lib/presentation/screens/more_screen.dart \
  test/tools_screen_test.dart
git commit -m "feat(tools): menu Alat di Lainnya + layar indeks + rute /tools"
```

---

### Task 6: Layar Konversi CSV

**Files:**
- Modify: `lib/core/constants/app_strings.dart` (string tambahan)
- Create: `lib/presentation/screens/csv_convert_screen.dart`
- Modify: `lib/core/router/app_router.dart` (rute `/tools/csv-convert`)

- [ ] **Step 1: Tambah string UI**

Di blok `// Menu Alat` pada `app_strings.dart`:

```dart
  static const toolsPickFile = 'Pilih Berkas CSV';
  static const toolsReadFailed = 'Gagal membaca berkas';
  static const toolsNoRows = 'Tidak ada baris valid';
  static const toolsWriteFailed = 'Gagal menulis berkas';
  static const toolsSaved = 'Berkas disimpan';
  static const toolsFormatSeating = 'Format tempat duduk terdeteksi';
  static const toolsFormatGeneric = 'Format umum — pilih kolom';
  static const toolsPickNamaColumn = 'Pilih kolom nama dulu';
  static const toolsExportShare = 'Ekspor & Bagikan';
  static const toolsSaveToFolder = 'Simpan ke folder';
  static const toolsOpenImport = 'Buka Impor CSV';
  static const toolsRowsFound = ' baris siap diimpor';
  static const toolsCsvShareText = 'CSV impor Hadir';
  static const toolsIdPrefix = 'Prefix ID';
```

- [ ] **Step 2: Buat layar**

`lib/presentation/screens/csv_convert_screen.dart`:

```dart
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:hadir/core/constants/app_strings.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/core/utils/csv_converter.dart';

class CsvConvertScreen extends ConsumerStatefulWidget {
  const CsvConvertScreen({super.key});

  @override
  ConsumerState<CsvConvertScreen> createState() => _CsvConvertScreenState();
}

class _CsvConvertScreenState extends ConsumerState<CsvConvertScreen> {
  List<List<String>> _source = const [];
  List<List<String>> _output = const [];
  CsvFormat? _format;
  int? _namaCol;
  int? _instansiCol;
  int? _noMejaCol;
  String _prefix = 'TAMU-';
  bool _busy = false;

  int get _columnCount =>
      _source.isEmpty ? 0 : _source.map((row) => row.length).reduce((a, b) => a > b ? a : b);

  String _decode(List<int> bytes) {
    try {
      return utf8.decode(bytes);
    } catch (_) {
      return latin1.decode(bytes);
    }
  }

  Future<void> _pick() async {
    setState(() => _busy = true);
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
      );
      if (files.isEmpty) {
        setState(() => _busy = false);
        return;
      }
      final rows = CsvConverter.decode(_decode(await files.first.readAsBytes()));
      final format = CsvConverter.detect(rows);
      setState(() {
        _source = rows;
        _format = format;
        _namaCol = format == CsvFormat.generic && rows.isNotEmpty ? 0 : null;
        _instansiCol = null;
        _noMejaCol = null;
        _busy = false;
        _rebuild();
      });
    } catch (e) {
      setState(() => _busy = false);
      _snack('${AppStrings.toolsReadFailed}: $e');
    }
  }

  void _rebuild() {
    if (_format == CsvFormat.seating) {
      _output = CsvConverter.convertSeating(_source);
    } else if (_format == CsvFormat.generic && _namaCol != null) {
      _output = CsvConverter.convertGeneric(
        _source,
        ColumnMapping(
          nama: _namaCol!,
          instansi: _instansiCol,
          noMeja: _noMejaCol,
          idPrefix: _prefix,
        ),
      );
    } else {
      _output = const [];
    }
  }

  String _stamp() {
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${now.year}${two(now.month)}${two(now.day)}_'
        '${two(now.hour)}${two(now.minute)}${two(now.second)}';
  }

  Future<String?> _writeFile() async {
    if (_output.length <= 1) {
      _snack(AppStrings.toolsNoRows);
      return null;
    }
    final service = ref.read(fileServiceProvider);
    final dir = await service.toolsDir();
    final path = '$dir/import_${_stamp()}.csv';
    final ok = await service.writeAsBytes(path, utf8.encode(CsvConverter.encode(_output)));
    if (!ok) {
      _snack(AppStrings.toolsWriteFailed);
      return null;
    }
    return path;
  }

  Future<void> _exportAndShare() async {
    final path = await _writeFile();
    if (path == null) return;
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(path, mimeType: 'text/csv')],
        text: AppStrings.toolsCsvShareText,
      ),
    );
  }

  Future<void> _saveToFolder() async {
    final path = await _writeFile();
    if (path == null) return;
    final saved = await FlutterFileDialog.saveFile(
      params: SaveFileDialogParams(sourceFilePath: path),
    );
    if (saved != null) _snack(AppStrings.toolsSaved);
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  String _columnLabel(int index) {
    final header = _source.isEmpty || index >= _source.first.length ? '' : _source.first[index];
    final name = header.isEmpty ? 'kolom ${index + 1}' : header;
    return '$index — $name';
  }

  Widget _columnDropdown({
    required String label,
    required int? value,
    required ValueChanged<int?> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DropdownButtonFormField<int?>(
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
        items: [
          const DropdownMenuItem<int?>(value: null, child: Text('—')),
          for (var i = 0; i < _columnCount; i++)
            DropdownMenuItem<int?>(value: i, child: Text(_columnLabel(i))),
        ],
        onChanged: onChanged,
      ),
    );
  }

  List<Widget> _mappingFields() {
    if (_format != CsvFormat.generic) return const [];
    return [
      _columnDropdown(
        label: 'Kolom nama *',
        value: _namaCol,
        onChanged: (v) => setState(() {
          _namaCol = v;
          _rebuild();
        }),
      ),
      _columnDropdown(
        label: 'Kolom instansi',
        value: _instansiCol,
        onChanged: (v) => setState(() {
          _instansiCol = v;
          _rebuild();
        }),
      ),
      _columnDropdown(
        label: 'Kolom no. meja',
        value: _noMejaCol,
        onChanged: (v) => setState(() {
          _noMejaCol = v;
          _rebuild();
        }),
      ),
      TextFormField(
        initialValue: _prefix,
        decoration: const InputDecoration(
          labelText: AppStrings.toolsIdPrefix,
          border: OutlineInputBorder(),
        ),
        onChanged: (v) => setState(() {
          _prefix = v;
          _rebuild();
        }),
      ),
    ];
  }

  Widget _preview() {
    final rows = _output.skip(1).take(5).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${_output.length <= 1 ? 0 : _output.length - 1}${AppStrings.toolsRowsFound}',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text(row.join(' | '), style: const TextStyle(fontSize: 12)),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final canExport = _output.length > 1;
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.toolsCsvTitle),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FilledButton.icon(
            onPressed: _busy ? null : _pick,
            icon: const Icon(Icons.folder_open),
            label: const Text(AppStrings.toolsPickFile),
          ),
          if (_format != null) ...[
            const SizedBox(height: 16),
            Text(
              _format == CsvFormat.seating
                  ? AppStrings.toolsFormatSeating
                  : AppStrings.toolsFormatGeneric,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ],
          const SizedBox(height: 16),
          ..._mappingFields(),
          if (_format == CsvFormat.generic && _namaCol == null)
            const Text(AppStrings.toolsPickNamaColumn),
          if (canExport) _preview(),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: canExport ? _exportAndShare : null,
            child: const Text(AppStrings.toolsExportShare),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: canExport ? _saveToFolder : null,
            child: const Text(AppStrings.toolsSaveToFolder),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => context.push('/csv-import'),
            child: const Text(AppStrings.toolsOpenImport),
          ),
        ],
      ),
    );
  }
}
```

- [ ] **Step 3: Daftarkan rute**

Di `app_router.dart`, setelah rute `/tools`:

```dart
      GoRoute(
        path: '/tools/csv-convert',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const CsvConvertScreen(),
      ),
```

- [ ] **Step 4: Verifikasi**

Run: `flutter analyze`
Expected: `No issues found!`

Run: `flutter test test/tools_screen_test.dart test/csv_converter_test.dart --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn`
Expected: `All tests passed!`

- [ ] **Step 5: Uji manual (wajib, di device/emulator)**

1. `flutter run --dart-define=QR_ENCRYPTION_KEY=...`
2. Salin `tool/TUTUP TAHUN 2026_2027 - List Tempat Duduk A.csv` ke perangkat.
3. Lainnya → Alat → Konversi CSV → pilih berkas itu.
4. Expected: `Format tempat duduk terdeteksi`, jumlah baris sama dengan `wc -l tool/import_ready.csv` dikurangi 1 (patokan: 175 baris data).
5. Ekspor & Bagikan → berkas `import_*.csv` di share sheet; buka lewat Buka Impor CSV → daftar tamu terisi.

- [ ] **Step 6: Commit**

```bash
git add lib/core/constants/app_strings.dart lib/presentation/screens/csv_convert_screen.dart \
  lib/core/router/app_router.dart
git commit -m "feat(tools): layar konversi CSV (seating + generik) dengan ekspor & share"
```

---

### Task 7: Layar Ekstraksi Gambar Kartu

**Files:**
- Modify: `lib/core/constants/app_strings.dart` (string tambahan)
- Create: `lib/presentation/screens/pdf_card_extract_screen.dart`
- Modify: `lib/core/router/app_router.dart` (rute `/tools/pdf-extract`)

- [ ] **Step 1: Tambah string UI**

Di blok `// Menu Alat`:

```dart
  static const toolsPickPdf = 'Pilih Berkas PDF';
  static const toolsPdfOpenFailed = 'Gagal membuka PDF';
  static const toolsPdfGrid = 'Grid';
  static const toolsPdfDpi = 'DPI';
  static const toolsPdfRows = 'Baris';
  static const toolsPdfCols = 'Kolom';
  static const toolsPdfPrefix = 'Prefix nama';
  static const toolsPdfCutAll = 'Potong Semua';
  static const toolsPdfCancel = 'Batal';
  static const toolsPdfShareAll = 'Bagikan semua';
  static const toolsPdfPages = 'halaman';
  static const toolsPdfCards = 'kartu';
  static const toolsPdfShareText = 'Kartu hasil ekstraksi';
  static const toolsPdfNoCards = 'Belum ada kartu';
```

- [ ] **Step 2: Buat layar**

`lib/presentation/screens/pdf_card_extract_screen.dart`:

```dart
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:pdfrx/pdfrx.dart';
import 'package:share_plus/share_plus.dart';
import 'package:hadir/core/constants/app_strings.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/core/utils/card_slicer.dart';

class PdfCardExtractScreen extends ConsumerStatefulWidget {
  const PdfCardExtractScreen({super.key});

  @override
  ConsumerState<PdfCardExtractScreen> createState() =>
      _PdfCardExtractScreenState();
}

class _PdfCardExtractScreenState extends ConsumerState<PdfCardExtractScreen> {
  static const _previewDpi = 150;
  static const _dpiOptions = [150, 250, 300];

  PdfDocument? _doc;
  CardGrid _grid = CardGrid.uniform(CardSlicer.fallbackCols, CardSlicer.fallbackRows);
  Uint8List? _preview;
  int _dpi = 250;
  String _prefix = 'KARTU';
  bool _busy = false;
  bool _cancel = false;
  String? _status;
  List<String> _written = const [];

  @override
  void dispose() {
    _doc?.dispose();
    super.dispose();
  }

  Future<img.Image> _render(PdfDocument doc, int pageIndex, int dpi) async {
    final page = doc.pages[pageIndex];
    final scale = dpi / 72.0;
    final rendered = await page.render(
      width: (page.width * scale).round(),
      height: (page.height * scale).round(),
    );
    if (rendered == null) throw StateError('render gagal');
    return img.Image.fromBytes(
      width: rendered.width,
      height: rendered.height,
      bytes: rendered.pixels.buffer,
      order: img.ChannelOrder.bgra,
    );
  }

  Future<void> _pick() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (files.isEmpty) return;

    setState(() {
      _busy = true;
      _status = null;
      _written = const [];
      _preview = null;
    });

    try {
      final doc = await PdfDocument.openFile(files.first.path!);
      final page = await _render(doc, 0, _previewDpi);
      final grid = CardSlicer.detectGrid(page);
      final png = img.encodePng(page);
      _doc?.dispose();
      setState(() {
        _doc = doc;
        _grid = grid;
        _preview = Uint8List.fromList(png);
        _busy = false;
      });
    } catch (e) {
      debugPrint('pdf open error: $e');
      setState(() {
        _busy = false;
        _status = AppStrings.toolsPdfOpenFailed;
      });
    }
  }

  void _setGrid(int cols, int rows) {
    setState(() => _grid = CardGrid.uniform(cols, rows));
  }

  Future<void> _cutAll() async {
    final doc = _doc;
    if (doc == null) return;

    setState(() {
      _busy = true;
      _cancel = false;
      _written = const [];
    });

    final service = ref.read(fileServiceProvider);
    final dir = await service.toolsDir(dirName: 'kartu_${_stamp()}');
    final prefix = CardSlicer.sanitizePrefix(_prefix);
    final written = <String>[];
    var cardNo = 0;
    var skippedPages = 0;

    for (var p = 0; p < doc.pages.length; p++) {
      if (_cancel) break;
      try {
        final page = await _render(doc, p, _dpi);
        final result = CardSlicer.slice(page, _grid);
        for (final card in result.cards) {
          if (_cancel) break;
          cardNo++;
          final name =
              'kartu_${cardNo.toString().padLeft(3, '0')}_$prefix.jpg';
          final ok = await service.writeAsBytes(
            '$dir/$name',
            img.encodeJpg(card, quality: 90),
          );
          if (ok) written.add('$dir/$name');
          if (mounted) {
            setState(() {
              _status = '${AppStrings.toolsPdfPages} ${p + 1}/'
                  '${doc.pages.length} · ${AppStrings.toolsPdfCards} $cardNo';
            });
          }
        }
      } catch (e) {
        skippedPages++;
        debugPrint('page ${p + 1} gagal: $e');
      }
    }

    if (!mounted) return;
    setState(() {
      _busy = false;
      _written = written;
      _status = skippedPages == 0
          ? '${written.length} ${AppStrings.toolsPdfCards}'
          : '${written.length} ${AppStrings.toolsPdfCards} · '
              '$skippedPages ${AppStrings.toolsPdfPages} dilewati';
    });
  }

  String _stamp() {
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${now.year}${two(now.month)}${two(now.day)}_'
        '${two(now.hour)}${two(now.minute)}${two(now.second)}';
  }

  Future<void> _shareAll() async {
    if (_written.isEmpty) {
      _snack(AppStrings.toolsPdfNoCards);
      return;
    }
    await SharePlus.instance.share(
      ShareParams(
        files: [for (final path in _written) XFile(path, mimeType: 'image/jpeg')],
        text: AppStrings.toolsPdfShareText,
      ),
    );
  }

  Future<void> _saveAll() async {
    if (_written.isEmpty) {
      _snack(AppStrings.toolsPdfNoCards);
      return;
    }
    final directory = await FlutterFileDialog.pickDirectory();
    if (directory == null) return;
    final service = ref.read(fileServiceProvider);
    for (final path in _written) {
      final bytes = await service.readAsBytes(path);
      if (bytes == null) continue;
      await FlutterFileDialog.saveFileToDirectory(
        directory: directory,
        data: Uint8List.fromList(bytes),
        fileName: path.split('/').last,
        mimeType: 'image/jpeg',
      );
    }
    _snack(AppStrings.toolsSaved);
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _gridPainter() {
    return Stack(
      children: [
        if (_preview != null) Image.memory(_preview!, fit: BoxFit.contain),
        Positioned.fill(
          child: CustomPaint(painter: _GridLinesPainter(_grid)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = _doc?.pages.length ?? 0;
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.toolsPdfTitle),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FilledButton.icon(
            onPressed: _busy ? null : _pick,
            icon: const Icon(Icons.picture_as_pdf),
            label: const Text(AppStrings.toolsPickPdf),
          ),
          if (pages > 0) ...[
            const SizedBox(height: 16),
            AspectRatio(aspectRatio: 1 / 1.414, child: _gridPainter()),
            const SizedBox(height: 8),
            Text(
              '${_grid.cols} × ${_grid.rows} · $pages ${AppStrings.toolsPdfPages}',
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    key: ValueKey('rows-${_grid.rows}-${_grid.cols}'),
                    initialValue: _grid.rows,
                    decoration: const InputDecoration(
                      labelText: AppStrings.toolsPdfRows,
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (var i = 1; i <= 10; i++)
                        DropdownMenuItem(value: i, child: Text('$i')),
                    ],
                    onChanged: (v) => _setGrid(_grid.cols, v ?? _grid.rows),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    key: ValueKey('cols-${_grid.cols}-${_grid.rows}'),
                    initialValue: _grid.cols,
                    decoration: const InputDecoration(
                      labelText: AppStrings.toolsPdfCols,
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (var i = 1; i <= 10; i++)
                        DropdownMenuItem(value: i, child: Text('$i')),
                    ],
                    onChanged: (v) => _setGrid(v ?? _grid.cols, _grid.rows),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: _dpi,
                    decoration: const InputDecoration(
                      labelText: AppStrings.toolsPdfDpi,
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final dpi in _dpiOptions)
                        DropdownMenuItem(value: dpi, child: Text('$dpi')),
                    ],
                    onChanged: (v) => setState(() => _dpi = v ?? _dpi),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    initialValue: _prefix,
                    decoration: const InputDecoration(
                      labelText: AppStrings.toolsPdfPrefix,
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (v) => _prefix = v,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (_busy && _status != null) ...[
              const LinearProgressIndicator(),
              const SizedBox(height: 8),
              Text(_status!),
            ],
            FilledButton(
              onPressed: _busy ? null : _cutAll,
              child: const Text(AppStrings.toolsPdfCutAll),
            ),
            if (_busy)
              OutlinedButton(
                onPressed: () => setState(() => _cancel = true),
                child: const Text(AppStrings.toolsPdfCancel),
              ),
            if (!_busy && _written.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(_status ?? ''),
              FilledButton(
                onPressed: _shareAll,
                child: const Text(AppStrings.toolsPdfShareAll),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _saveAll,
                child: const Text(AppStrings.toolsSaveToFolder),
              ),
            ],
            if (!_busy && _status != null && _written.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_status!),
              ),
          ],
        ],
      ),
    );
  }
}

class _GridLinesPainter extends CustomPainter {
  _GridLinesPainter(this.grid);

  final CardGrid grid;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFFF1744)
      ..strokeWidth = 1;
    for (final f in grid.cutX) {
      final x = f * size.width;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (final f in grid.cutY) {
      final y = f * size.height;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_GridLinesPainter oldDelegate) =>
      oldDelegate.grid.cutX != grid.cutX || oldDelegate.grid.cutY != grid.cutY;
}
```

Catatan: `import 'dart:ui' as ui;` tidak dipakai — hapus baris itu saat menulis berkas.

- [ ] **Step 3: Daftarkan rute**

Di `app_router.dart`, setelah rute `/tools/csv-convert`:

```dart
      GoRoute(
        path: '/tools/pdf-extract',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const PdfCardExtractScreen(),
      ),
```

- [ ] **Step 4: Verifikasi statis**

Run: `flutter analyze`
Expected: `No issues found!`

Run: `flutter test --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn`
Expected: `All tests passed!` (205 tes lama + 21 tes baru)

- [ ] **Step 5: Uji manual di device (wajib)**

1. Salin `tool/83e-11f1-9014-af24f9360c92.pdf` ke perangkat.
2. Lainnya → Alat → Ekstrak Gambar Kartu → pilih PDF.
3. Expected: pratinjau halaman 1 dengan garis potong, `2 × 5 · N halaman` (PDF contoh 18 halaman).
4. Potong Semua → progres, lalu `176 kartu` (patokan `ls tool/hasil_kartu | wc -l`).
5. Bagikan semua → sistem share sheet berisi banyak JPG; Simpan ke folder → pilih folder, cek berkas tertulis.
6. Buka satu JPG: isi kartu utuh, tanpa garis kartu tetangga.

- [ ] **Step 6: Commit**

```bash
git add lib/core/constants/app_strings.dart \
  lib/presentation/screens/pdf_card_extract_screen.dart lib/core/router/app_router.dart
git commit -m "feat(tools): ekstraksi gambar kartu dari PDF (pdfrx + deteksi selokan)"
```

---

### Task 8: Dokumentasi + gerbang penuh

**Files:**
- Modify: `README.md` (bagian fitur + section "Alat")
- Modify: `AGENTS.md` (struktur direktori + konvensi)

- [ ] **Step 1: README — daftar fitur**

Di `## Fitur Utama`, setelah butir **Backup / Restore**, tambah:

```markdown
- **Menu Alat** — Konversi CSV (daftar tempat duduk / CSV lain → CSV impor) dan ekstraksi gambar kartu dari PDF menjadi JPG per kartu; keduanya offline.
```

- [ ] **Step 2: README — section baru**

Sebelum `## Format QR Code`, tambah:

```markdown
## Alat (Lainnya → Alat)

Dua alur yang sebelumnya hanya lewat skrip di komputer, sekarang jalan di perangkat.

### Konversi CSV

1. Pilih berkas `.csv`. Format tempat duduk (blok `MEJA n`) dikenali otomatis.
2. Format lain → pilih kolom `nama` (wajib), `instansi`, `no meja`; `id` dibuat `TAMU-001`, `TAMU-002`, … (prefix bisa diubah).
3. Pratinjau 5 baris + jumlah baris, lalu **Ekspor & Bagikan** atau **Simpan ke folder**.
4. **Buka Impor CSV** untuk langsung memakai berkas hasil.

Keluaran memakai header `id,nama,instansi,noMeja,kehadiran` — sama dengan importer aplikasi.

### Ekstraksi Gambar Kartu

1. Pilih berkas `.pdf` berisi banyak kartu.
2. Aplikasi merender halaman, mencari **selokan putih** antar kartu, lalu menghitung grid (fallback 2×5 bila selokan tidak terdeteksi). Baris/kolom bisa dikoreksi manual di layar.
3. Atur DPI (150/250/300, default 250) dan prefix nama, lalu **Potong Semua**.
4. Hasil: `kartu_001_<PREFIX>.jpg`, `kartu_002_…` di folder app; **Bagikan semua** atau **Simpan ke folder**.

Batasan: grid dihitung dari ruang kosong hasil render, bukan dari objek vektor PDF, jadi PDF dengan latar berwarna atau kartu yang saling menempel bisa perlu koreksi manual. Nama kartu tidak diambil dari teks PDF (tanpa OCR).
```

- [ ] **Step 3: AGENTS.md — struktur + aturan**

Di blok struktur `lib/core/`, ubah baris `utils/` menjadi:

```markdown
│   ├── services/file_service.dart      # Wrapper I/O file (termasuk folder alat)
│   └── utils/                         # backup, PDF (QR/badge/stats), CSV, crypto, QR layout, help,
│                                      #   csv_converter (konversi CSV), card_slicer (potong kartu)
```

Tambah di daftar `presentation/screens/`:

```markdown
    ├── screens/                       # ... tools, csv_convert, pdf_card_extract
```

Tambah aturan baru setelah blok **CSV & PDF Export**:

```markdown
### Menu Alat (tools)
- Rute: `/tools` → `/tools/csv-convert`, `/tools/pdf-extract` (full-screen, `parentNavigatorKey`, bebas PIN).
- `CsvConverter` & `CardSlicer` wajib tetap murni (tanpa `dart:io`, tanpa plugin) supaya bisa diuji di `flutter test`.
- Render PDF hanya di `pdf_card_extract_screen.dart` lewat `pdfrx`; deteksi grid & crop ada di `CardSlicer`.
- Semua tulis-berkas lewat `FileService` (`toolsDir`, `createDir`, `writeAsBytes`); SAF lewat `flutter_file_dialog`.
```

- [ ] **Step 4: Gerbang penuh**

Catatan: baseline repo sudah punya **50 info** `deprecated_member_use` (`package:flutter/material.dart` → `material_ui`, Flutter 3.47). Gerbang memakai `flutter analyze` biasa dan mensyaratkan **tidak ada issue baru** di atas baseline itu; migrasi import material di luar scope plan ini.

```bash
dart format .
dart format --set-exit-if-changed .
flutter analyze
flutter test --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn
flutter build apk --debug --dart-define=QR_ENCRYPTION_KEY="$(echo "tambak306" | sha256sum | cut -c1-32)"
```

Expected: format tanpa perubahan, `flutter analyze` tidak menambah issue di atas baseline 50, semua tes lulus (≥226), APK debug terbangun.

- [ ] **Step 5: Commit**

```bash
git add README.md AGENTS.md
git commit -m "docs(tools): dokumentasikan menu Alat (konversi CSV + ekstraksi kartu)"
```

---

## Catatan eksekusi

- Urutan wajib: Task 1 → 2 → 3 → 4 → 5 → 6 → 7 → 8. Task 6/7 bergantung pada util dari Task 2/3 dan `toolsDir` dari Task 4.
- Jangan menambah tes PDF otomatis: pdfium tidak tersedia di `flutter test` host.
- `CardSlicer.sanitizePrefix` sengaja tinggal di `card_slicer.dart` (aturan nama berkas kartu), bukan di `CsvConverter` seperti tertulis di spec — koreksi kecil terhadap spec.
- Jika `flutter_file_dialog` gagal terpasang, turunkan ke `^3.0.2` lalu jalankan ulang Task 1 Step 3 sebelum lanjut.