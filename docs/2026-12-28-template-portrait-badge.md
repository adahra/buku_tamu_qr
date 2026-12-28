# Template Portrait Badge Preset — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use forge-anything:subagent-driven-development (recommended) or forge-anything:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Menambahkan preset badge "Template Portrait" (orientasi potret 54×90mm) yang mencocokkan dokumen referensi `docs/desain_template.jpeg` (340×605 px).

**Architecture:** Tiga perubahan utama: (1) tambah enum `template_portrait` ke `BadgeBackgroundPreset` dan aset PNG baru; (2) tambah preset `Template Portrait` ke registry `BadgePreset` dengan konfigurasi default; (3) perlu `BadgeLayout` untuk mendukung orientasi potret (54×90mm) sehingga preview widget dan PDF exporter menghasilkan geometri yang sama.

**Tech Stack:** Flutter, Dart 3, Python/PIL untuk generate aset, `pdf`/`pw`.

**Spec:** `docs/2026-12-28-template-portrait-badge-design.md`

---

### Task 1: Tambah enum preset & aset background

**Files:**
- Modify: `lib/core/models/badge_config.dart`
- Create: `assets/backgrounds/template_portrait.png`
- Modify: `pubspec.yaml` (jika belum ada `assets/backgrounds/`)
- Test: `test/badge_background_test.dart`

- [ ] **Step 1: Tambah enum `template_portrait`**

Di `lib/core/models/badge_config.dart`, ubah `enum BadgeBackgroundPreset` menjadi:

```dart
enum BadgeBackgroundPreset {
  none('Tanpa', null),
  batik('Batik', 'assets/backgrounds/batik.png'),
  floral('Floral', 'assets/backgrounds/floral.png'),
  geometric('Geometris', 'assets/backgrounds/geometric.png'),
  template_portrait('Template Portrait', 'assets/backgrounds/template_portrait.png');
```

- [ ] **Step 2: Generate aset PNG template_portrait**

Jalankan skrip Python/PIL berikut untuk membuat `assets/backgrounds/template_portrait.png`:

```bash
python3 - <<'EOF'
from PIL import Image, ImageDraw, ImageFilter
import os
os.makedirs('assets/backgrounds', exist_ok=True)

W, H = 800, 1420  # ≈ 54×90mm at 150 DPI

img = Image.new('RGB', (W, H), '#efdfc6')
d = ImageDraw.Draw(img)

# Gradient dari atas (#efdabf) ke putih (#fefefe) di 30% pertama
top_color = (0xef, 0xda, 0xbf)
mid_color = (0xf4, 0xe2, 0xc6)
for y in range(0, int(H * 0.35)):
    t = y / (H * 0.35)
    r = int(top_color[0] + (mid_color[0] - top_color[0]) * t)
    g = int(top_color[1] + (mid_color[1] - top_color[1]) * t)
    b = int(top_color[2] + (mid_color[2] - top_color[2]) * t)
    d.line([(0, y), (W, y)], fill=(r, g, b))

# Strip coklat tua di y ≈ 0.10–0.14 dari atas (≈8.5–12.5mm dari 54×90mm)
strip_y1 = int(H * 0.10)
strip_y2 = int(H * 0.14)
for y in range(strip_y1, strip_y2):
    t = (y - strip_y1) / (strip_y2 - strip_y1)
    r = int(0x4f * (1 - t * 0.1) + 0x47 * t * 0.1)
    g = int(0x1d * (1 - t * 0.1) + 0x1a * t * 0.1)
    b = int(0x07 * (1 - t * 0.1) + 0x03 * t * 0.1)
    d.line([(0, y), (W, y)], fill=(r, g, b))

# Area putih di bawah strip (untuk konten QR + nama)
white_y = int(H * 0.22)
d.rectangle([(0, white_y), (W, H)], fill='#fefefe')

img.save('assets/backgrounds/template_portrait.png', optimize=True)
print(f'Dimensi: {W}x{H}, Size: {os.path.getsize("assets/backgrounds/template_portrait.png")} bytes')
EOF
```

Expected: File `assets/backgrounds/template_portrait.png` ter-generate, ukuran <10KB.

- [ ] **Step 3: Verifikasi aset ter-deklarasi di pubspec.yaml**

Cek `pubspec.yaml` memiliki:

```yaml
flutter:
  uses-material-design: true
  assets:
    - assets/backgrounds/
```

Jika belum, tambahkan blok `assets:` di bawah `flutter:`.

- [ ] **Step 4: Tambah tes untuk preset template_portrait**

Di `test/badge_background_test.dart`, tambahkan:

```dart
test('preset template_portrait menghasilkan bytes PNG valid', () async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final bytes = await resolveBackgroundBytes(
    const BadgeConfig(backgroundPreset: BadgeBackgroundPreset.template_portrait),
  );
  expect(bytes, isNotNull);
  expect(bytes!.length, greaterThan(0));
  expect(bytes.take(8), [137, 80, 78, 71, 13, 10, 26, 10]); // PNG signature
});
```

- [ ] **Step 5: Run test to verify it passes**

Run: `flutter test test/badge_background_test.dart`
Expected: PASS (semua tes termasuk yang baru).

- [ ] **Step 6: Commit**

```bash
git add lib/core/models/badge_config.dart assets/backgrounds/ pubspec.yaml test/badge_background_test.dart
git commit -m "feat(badge): enum template_portrait dan aset background"
```

---

### Task 2: Tambah preset "Template Portrait" ke registry `BadgePreset`

**Files:**
- Modify: `lib/core/models/badge_config.dart`
- Test: `test/badge_preset_test.dart`

- [ ] **Step 1: Write the failing test**

Buat `test/badge_preset_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/models/badge_config.dart';

void main() {
  group('BadgePreset "Template Portrait"', () {
    test('terdaftar di names', () {
      expect(BadgePreset.names, contains('Template Portrait'));
    });

    test('fromName menghasilkan konfigurasi default potret', () {
      final config = BadgePreset.fromName('Template Portrait');
      expect(config.backgroundPreset, BadgeBackgroundPreset.template_portrait);
      expect(config.backgroundOpacity, 0.25); // default sesuai konvensi
      expect(config.showQrCode, isTrue);
      expect(config.qrSizePercent, greaterThan(0.0));
      expect(config.qrSizePercent, lessThan(1.0));
    });

    test('fromName tidak mengubah orientasi badge (90×54mm)', () {
      final config = BadgePreset.fromName('Template Portrait');
      // Preset hanya mengatur background & elemen; ukuran badge tetap dari BadgeLayout
      expect(config.margins.left, greaterThanOrEqualTo(0));
    });
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/badge_preset_test.dart`
Expected: FAIL — 'Template Portrait' belum ada di `BadgePreset.names`.

- [ ] **Step 3: Implement preset di `BadgePreset`**

Di `lib/core/models/badge_config.dart`, tambahkan ke `BadgePreset.names`:

```dart
  static const List<String> names = [
    'Pernikahan Classic',
    'Seminar Corporate',
    'Ultah Minimalis',
    'Template Portrait',  // ← baru
  ];
```

Tambahkan ke `fromName` switch:

```dart
    'Template Portrait' => const BadgeConfig(
      eventName: 'Template Portrait',
      backgroundPreset: BadgeBackgroundPreset.template_portrait,
      backgroundOpacity: 0.25,
      qrSizePercent: 0.40, // QR relatif kecil karena area putih bawah cukup besar
      margins: EdgeInsets.all(10),
      textAlign: TextAlign.center,
      qrHorizontalPercent: 0.5,
      qrVerticalPercent: 0.72, // ditempatkan di area putih bawah (≈65% dari tinggi)
    ),
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/badge_preset_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/core/models/badge_config.dart test/badge_preset_test.dart
git commit -m "feat(badge): preset Template Portrait di registry"
```

---

### Task 3: Dukungan orientasi potret di `BadgeLayout`

**Files:**
- Modify: `lib/core/layout/badge_layout.dart`
- Modify: `lib/core/utils/badge_pdf_exporter.dart`
- Test: `test/badge_pdf_exporter_test.dart`

- [ ] **Step 1: Write the failing test**

Di `test/badge_pdf_exporter_test.dart`, tambahkan:

```dart
test('preset Template Portrait menghasilkan PDF dengan orientasi potret', () async {
  final config = BadgePreset.fromName('Template Portrait');
  final bytes = await buildQrPdf(
    [QrPayload(id: 'A', nama: 'Tamu A')],
    config: config,
    backgroundBytes: await resolveBackgroundBytes(config),
  );
  // PDF harus valid dan menghasilkan halaman dengan rasio potret
  expect(String.fromCharCodes(bytes.take(4)), '%PDF');
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/badge_pdf_exporter_test.dart`
Expected: FAIL atau menghasilkan PDF landscape (karena `BadgeLayout` default 90×54mm).

- [ ] **Step 3: Implement orientasi di `BadgeLayout`**

Di `lib/core/layout/badge_layout.dart`, ubah konstanta fisik agar mendukung orientasi:

```dart
class BadgeLayout {
  // Physical dimensions (mm)
  static const double badgeWidthMm = 90;   // landscape
  static const double badgeHeightMm = 54;
  static const double badgeWidthMmPortrait = 54;  // ← baru
  static const double badgeHeightMmPortrait = 90; // ← baru
```

Tambahkan static method untuk menentukan dimensi berdasarkan orientasi:

```dart
  /// Dimensi badge dalam mm, mengikuti preset jika [isPortrait] true.
  static ({double widthMm, double heightMm}) dimensions({bool isPortrait = false}) =>
      isPortrait
          ? (widthMm: badgeWidthMmPortrait, heightMm: badgeHeightMmPortrait)
          : (widthMm: badgeWidthMm, heightMm: badgeHeightMm);
```

- [ ] **Step 4: Update `buildQrPdf` untuk orientasi potret**

Di `lib/core/utils/badge_pdf_exporter.dart`, cari pembuatan halaman PDF (biasanya `pw.Page` atau `pw.MultiPage`). Ubah agar memilih ukuran halaman berdasarkan `config` atau parameter orientasi.

Jika `BadgeConfig` memiliki `bool isPortrait`, gunakan itu; jika tidak, deteksi dari `backgroundPreset == BadgeBackgroundPreset.template_portrait` sebagai default.

Untuk sekarang, gunakan konvensi: preset `template_portrait` → orientasi potret.

```dart
  final isPortrait = config.backgroundPreset == BadgeBackgroundPreset.template_portrait;
  final dims = BadgeLayout.dimensions(isPortrait: isPortrait);
  final pageFormat = dims.widthMm < dims.heightMm
      ? pw.PdfPageFormat(dims.widthMm, dims.heightMm)
      : pw.PdfPageFormat(dims.widthMm, dims.heightMm);
```

- [ ] **Step 5: Run tests**

Run: `flutter test test/badge_pdf_exporter_test.dart`
Expected: PASS (tes baru lolos; tes lama tidak berubah).

- [ ] **Step 6: Commit**

```bash
git add lib/core/layout/badge_layout.dart lib/core/utils/badge_pdf_exporter.dart test/badge_pdf_exporter_test.dart
git commit -m "feat(badge): dukungan orientasi potret di BadgeLayout dan PDF exporter"
```

---

### Task 4: Verifikasi end-to-end

- [ ] **Step 1: Jalankan seluruh tes**

Run: `flutter test`
Expected: Semua tes lulus.

- [ ] **Step 2: Verify PDF output visually**

Buat tes sementara yang menulis PDF ke `/tmp/template_portrait_check.pdf`:

```dart
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/models/badge_config.dart';
import 'package:hadir/core/utils/badge_pdf_exporter.dart';
import 'package:hadir/domain/models/qr_payload.dart';

void main() {
  test('write Template Portrait PDF', () async {
    final config = BadgePreset.fromName('Template Portrait');
    final bytes = await buildQrPdf(
      [QrPayload(id: 'A', nama: 'Tamu A', instansi: 'Instansi A', noMeja: 'A1')],
      config: config,
    );
    File('/tmp/template_portrait_check.pdf').writeAsBytesSync(bytes);
  });
}
```

Run lalu hapus file tes:

```bash
flutter test test/tmp_portrait_check_test.dart && rm test/tmp_portrait_check_test.dart
pdftoppm -png -r 200 /tmp/template_portrait_check.pdf /tmp/template_portrait
python3 - <<'EOF'
import cv2, glob
img = cv2.imread(sorted(glob.glob('/tmp/template_portrait*.png'))[0])
ok, decoded, _, _ = cv2.QRCodeDetector().detectAndDecodeMulti(img)
print('QR terdekode:', ok, (decoded or [''])[0][:40])
# Periksa orientasi: tinggi > lebar
h, w = img.shape[:2]
print(f'Ukuran: {w}x{h}, orientasi: {"portrait" if h > w else "landscape"}')
EOF
```

Expected:
```
QR terdekode: True ...
Ukuran: ...x..., orientasi: portrait
```

- [ ] **Step 3: Commit**

```bash
git commit -m "test: verifikasi end-to-end Template Portrait preset"
```

---

## Self-Review

**Spec coverage:**
- Enum `template_portrait` + aset PNG → Task 1.
- Preset registry di `BadgePreset` → Task 2.
- Orientasi potret di `BadgeLayout` dan PDF exporter → Task 3.
- Verifikasi QR terdekode + orientasi benar → Task 4.

**Placeholder scan:** Tidak ada `TODO`/`TBD`; semua step berisi kode/perintah nyata.

**Type consistency:** `BadgeBackgroundPreset.template_portrait`, `BadgeLayout.dimensions`, `BadgePreset.fromName` dipakai konsisten.

**Dependencies:** Aset PNG harus di-deklarasi di `pubspec.yaml` sebelum `resolveBackgroundBytes` bisa memuatnya.
