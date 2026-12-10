# Background Kartu QR — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use forge-anything:subagent-driven-development (recommended) or forge-anything:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Menambahkan background bertema (preset atau gambar sendiri) per kartu QR pada Ekspor QR PDF, dengan slider opacity, alas putih QR, dan tombol Preview Kartu.

**Architecture:** Tiga field baru di `BadgeConfig` (`backgroundPreset`, `backgroundBase64`, `backgroundOpacity`). Gambar di-resolve di lapisan UI lewat helper async (`rootBundle` untuk preset), lalu `buildQrPdf` menerima `backgroundBytes` dan menggambar kartu sebagai `pw.Stack` (background → konten → QR beralas putih). Mini-preview memakai widget Flutter terpisah yang meniru tata letak kartu.

**Tech Stack:** Flutter, Dart 3, Riverpod, `pdf`/`pw`, `file_picker`, `qr_flutter`, `rootBundle`.

**Spec:** `docs/specs/2026-12-10-background-kartu-qr-design.md`

---

### Task 1: Model `BadgeConfig`

**Files:**
- Modify: `lib/core/models/badge_config.dart`
- Test: `test/badge_pdf_exporter_test.dart`

- [ ] **Step 1: Write the failing test**

Tambahkan di dalam `main()` pada `test/badge_pdf_exporter_test.dart`:

```dart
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
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/badge_pdf_exporter_test.dart`
Expected: FAIL — `BadgeBackgroundPreset` / `backgroundPreset` tidak didefinisikan.

- [ ] **Step 3: Implement the model**

Di `lib/core/models/badge_config.dart`, tambahkan enum di atas `class BadgeConfig`:

```dart
/// Preset background kartu QR. [assetPath] null berarti tanpa background.
enum BadgeBackgroundPreset {
  none('Tanpa', null),
  batik('Batik', 'assets/backgrounds/batik.png'),
  floral('Floral', 'assets/backgrounds/floral.png'),
  geometric('Geometris', 'assets/backgrounds/geometric.png');

  const BadgeBackgroundPreset(this.label, this.assetPath);

  final String label;
  final String? assetPath;
}
```

Tambahkan field setelah `logoBase64`:

```dart
  final BadgeBackgroundPreset backgroundPreset;
  final String? backgroundBase64;
  final double backgroundOpacity;
```

Di constructor:

```dart
    this.backgroundPreset = BadgeBackgroundPreset.none,
    this.backgroundBase64,
    this.backgroundOpacity = 0.25,
```

Di `copyWith` (parameter):

```dart
    BadgeBackgroundPreset? backgroundPreset,
    Object? backgroundBase64 = const _Unset(),
    double? backgroundOpacity,
```

Di body `copyWith`:

```dart
      backgroundPreset: backgroundPreset ?? this.backgroundPreset,
      backgroundBase64: backgroundBase64 is _Unset
          ? this.backgroundBase64
          : backgroundBase64 as String?,
      backgroundOpacity: backgroundOpacity ?? this.backgroundOpacity,
```

Tambahkan juga ke `==`, `hashCode` (`Object.hash`), dan `toString`.

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/badge_pdf_exporter_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/core/models/badge_config.dart test/badge_pdf_exporter_test.dart
git commit -m "feat(badge): tambah config background kartu QR"
```

---

### Task 2: Aset preset + resolver gambar

**Files:**
- Create: `assets/backgrounds/batik.png`, `assets/backgrounds/floral.png`, `assets/backgrounds/geometric.png`
- Modify: `pubspec.yaml`
- Create: `lib/core/utils/badge_background.dart`
- Test: `test/badge_background_test.dart`

- [ ] **Step 1: Generate the preset assets**

Run:

```bash
python3 - <<'EOF'
from PIL import Image, ImageDraw
import os
os.makedirs('assets/backgrounds', exist_ok=True)

def canvas():
    return Image.new('RGBA', (800, 800), (0, 0, 0, 0))

# Batik: kisi belah ketupat
img = canvas(); d = ImageDraw.Draw(img)
for y in range(-100, 900, 100):
    for x in range(-100, 900, 100):
        d.polygon([(x, y-45), (x+45, y), (x, y+45), (x-45, y)],
                  outline=(63, 81, 181, 60), width=6)
        d.ellipse([x-12, y-12, x+12, y+12], fill=(255, 179, 0, 50))
img.save('assets/backgrounds/batik.png')

# Floral: kelopak lembut
img = canvas(); d = ImageDraw.Draw(img)
for y in range(80, 800, 180):
    for x in range(80, 800, 180):
        for dx, dy in [(0, -28), (28, 0), (0, 28), (-28, 0)]:
            d.ellipse([x+dx-22, y+dy-22, x+dx+22, y+dy+22], fill=(216, 67, 121, 55))
        d.ellipse([x-10, y-10, x+10, y+10], fill=(255, 193, 7, 90))
img.save('assets/backgrounds/floral.png')

# Geometris: garis diagonal + titik
img = canvas(); d = ImageDraw.Draw(img)
for i in range(-800, 1600, 120):
    d.line([(i, 0), (i+800, 800)], fill=(0, 150, 136, 45), width=18)
for y in range(60, 800, 120):
    for x in range(60, 800, 120):
        d.ellipse([x-8, y-8, x+8, y+8], fill=(63, 81, 181, 60))
img.save('assets/backgrounds/geometric.png')
EOF
```

Expected: tiga file PNG di `assets/backgrounds/`.

- [ ] **Step 2: Declare assets in `pubspec.yaml`**

Ubah bagian `flutter:` menjadi:

```yaml
flutter:
  uses-material-design: true
  assets:
    - assets/backgrounds/
```

- [ ] **Step 3: Write the failing test**

Buat `test/badge_background_test.dart`:

```dart
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/models/badge_config.dart';
import 'package:hadir/core/utils/badge_background.dart';

void main() {
  test('gambar sendiri (base64) menang atas preset', () async {
    final bytes = await resolveBackgroundBytes(
      const BadgeConfig(
        backgroundPreset: BadgeBackgroundPreset.batik,
        backgroundBase64: 'AQID',
      ),
    );
    expect(bytes, [1, 2, 3]);
  });

  test('base64 tidak valid diabaikan', () async {
    final bytes = await resolveBackgroundBytes(
      const BadgeConfig(backgroundBase64: 'bukan-base64!!'),
    );
    expect(bytes, isNull);
  });

  test('tanpa preset dan tanpa gambar -> null', () async {
    expect(await resolveBackgroundBytes(const BadgeConfig()), isNull);
  });

  test('preset memuat aset yang dideklarasikan', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final bytes = await resolveBackgroundBytes(
      const BadgeConfig(backgroundPreset: BadgeBackgroundPreset.floral),
    );
    expect(bytes, isNotNull);
    expect(bytes!.isNotEmpty, isTrue);
    expect(bytes.take(8), [137, 80, 78, 71, 13, 10, 26, 10]); // signature PNG
  });
}
```

- [ ] **Step 4: Run test to verify it fails**

Run: `flutter test test/badge_background_test.dart`
Expected: FAIL — `badge_background.dart` belum ada.

- [ ] **Step 5: Implement the helper**

Buat `lib/core/utils/badge_background.dart`:

```dart
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:hadir/core/models/badge_config.dart';

/// Resolusi gambar background kartu QR.
/// Prioritas: gambar sendiri (base64) > preset (asset) > null.
Future<Uint8List?> resolveBackgroundBytes(BadgeConfig config) async {
  final custom = config.backgroundBase64;
  if (custom != null && custom.isNotEmpty) {
    try {
      final bytes = base64Decode(custom);
      return bytes.isEmpty ? null : bytes;
    } catch (_) {
      return null;
    }
  }

  final path = config.backgroundPreset.assetPath;
  if (path == null) return null;
  try {
    final data = await rootBundle.load(path);
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  } catch (_) {
    return null;
  }
}
```

- [ ] **Step 6: Run tests**

Run: `flutter test test/badge_background_test.dart`
Expected: PASS (4 tes).

- [ ] **Step 7: Commit**

```bash
git add assets/backgrounds pubspec.yaml lib/core/utils/badge_background.dart test/badge_background_test.dart
git commit -m "feat(badge): aset background preset dan resolver gambar"
```

---

### Task 3: Background di `buildQrPdf`

**Files:**
- Modify: `lib/core/utils/qr_pdf_exporter.dart`
- Test: `test/qr_pdf_exporter_test.dart`

- [ ] **Step 1: Write the failing test**

Tambahkan import `dart:convert` dan tes berikut di `test/qr_pdf_exporter_test.dart`:

```dart
    test('background gambar menghasilkan PDF valid', () async {
      final bytes = await buildQrPdf(
        [QrPayload(id: 'A', nama: 'Tamu A')],
        config: const BadgeConfig(backgroundOpacity: 1.0),
        backgroundBytes: base64Decode(_onePixelPngBase64),
      );

      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/qr_pdf_exporter_test.dart`
Expected: FAIL — parameter `backgroundBytes` tidak ada.

- [ ] **Step 3: Implement**

Di `lib/core/utils/qr_pdf_exporter.dart`:

1. Tambah parameter:

```dart
  Uint8List? backgroundBytes,
```

2. Sebelum loop halaman, siapkan:

```dart
  final backgroundImage = backgroundBytes == null
      ? null
      : pw.MemoryImage(backgroundBytes);
```

3. Ganti blok `return pw.Container(...)` di dalam `pageItems.map(...)` menjadi:

```dart
              final card = pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey400, width: 0.8),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Column(
                  mainAxisAlignment: pw.MainAxisAlignment.center,
                  crossAxisAlignment: config.textAlign == TextAlign.left
                      ? pw.CrossAxisAlignment.start
                      : config.textAlign == TextAlign.center
                      ? pw.CrossAxisAlignment.center
                      : pw.CrossAxisAlignment.end,
                  children: children,
                ),
              );

              if (backgroundImage == null) return card;

              return pw.Stack(
                children: [
                  pw.Positioned(
                    left: 0,
                    top: 0,
                    right: 0,
                    bottom: 0,
                    child: pw.ClipRRect(
                      horizontalRadius: 8,
                      verticalRadius: 8,
                      child: pw.Opacity(
                        opacity: config.backgroundOpacity.clamp(0.0, 1.0),
                        child: pw.Image(backgroundImage, fit: pw.BoxFit.cover),
                      ),
                    ),
                  ),
                  card,
                ],
              );
```

4. Beri alas putih pada QR: pada `pw.BarcodeWidget` tambahkan:

```dart
                          backgroundColor: PdfColors.white,
                          padding: const pw.EdgeInsets.all(2),
```

- [ ] **Step 4: Run tests**

Run: `flutter test test/qr_pdf_exporter_test.dart`
Expected: PASS (3 tes).

- [ ] **Step 5: Commit**

```bash
git add lib/core/utils/qr_pdf_exporter.dart test/qr_pdf_exporter_test.dart
git commit -m "feat(qr-pdf): background per kartu dengan alas putih QR"
```

---

### Task 4: Widget `QrCardPreview` + dialog

**Files:**
- Create: `lib/presentation/widgets/qr_card_preview.dart`

- [ ] **Step 1: Implement the widget**

Buat `lib/presentation/widgets/qr_card_preview.dart`:

```dart
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:hadir/core/models/badge_config.dart';

/// Mini-preview kartu QR yang meniru tata letak kartu pada Ekspor QR PDF.
class QrCardPreview extends StatelessWidget {
  const QrCardPreview({super.key, required this.config, this.backgroundBytes});

  final BadgeConfig config;
  final Uint8List? backgroundBytes;

  @override
  Widget build(BuildContext context) {
    final opacity = config.backgroundOpacity.clamp(0.0, 1.0);
    final logo = _decode(config.logoBase64);
    final qrSize = 90.0 * config.qrSizePercent;

    return AspectRatio(
      aspectRatio: 265 / 252,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Colors.white),
            if (backgroundBytes != null)
              Opacity(
                opacity: opacity,
                child: Image.memory(
                  backgroundBytes!,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: _crossAxisAlignment(config.textAlign),
                children: [
                  if (config.showLogo && logo != null)
                    SizedBox(
                      height: 32,
                      child: Image.memory(logo, fit: BoxFit.contain),
                    ),
                  if (config.showNama)
                    Text(
                      'Nama Tamu',
                      style: Theme.of(context).textTheme.titleSmall,
                      textAlign: config.textAlign,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  if (config.showInstansi)
                    Text(
                      'Instansi Contoh',
                      style: Theme.of(context).textTheme.bodySmall,
                      textAlign: config.textAlign,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  if (config.showNoMeja)
                    Text(
                      'Meja: A1',
                      style: Theme.of(context).textTheme.bodySmall,
                      textAlign: config.textAlign,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  if (config.showQrCode)
                    Expanded(
                      child: Align(
                        alignment: Alignment(
                          (config.qrHorizontalPercent - 0.5) * 2,
                          (config.qrVerticalPercent - 0.5) * 2,
                        ),
                        child: Container(
                          color: Colors.white,
                          padding: const EdgeInsets.all(2),
                          child: QrImageView(
                            data: '{"id":"preview"}',
                            size: qrSize,
                            backgroundColor: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade400, width: 0.8),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static CrossAxisAlignment _crossAxisAlignment(TextAlign align) =>
      switch (align) {
        TextAlign.left => CrossAxisAlignment.start,
        TextAlign.right => CrossAxisAlignment.end,
        _ => CrossAxisAlignment.center,
      };

  static Uint8List? _decode(String? encoded) {
    if (encoded == null || encoded.isEmpty) return null;
    try {
      final bytes = base64Decode(encoded);
      return bytes.isEmpty ? null : bytes;
    } catch (_) {
      return null;
    }
  }
}

/// Membuka dialog mini-preview kartu QR.
Future<void> showQrCardPreview(
  BuildContext context, {
  required BadgeConfig config,
  Uint8List? backgroundBytes,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Preview Kartu QR'),
      content: QrCardPreview(config: config, backgroundBytes: backgroundBytes),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Tutup'),
        ),
      ],
    ),
  );
}
```

- [ ] **Step 2: Analyze**

Run: `flutter analyze lib/presentation/widgets/qr_card_preview.dart`
Expected: No issues.

- [ ] **Step 3: Commit**

```bash
git add lib/presentation/widgets/qr_card_preview.dart
git commit -m "feat(badge): widget mini-preview kartu QR dan dialog"
```

---

### Task 5: Kontrol UI di `BadgeSettingsColumn`

**Files:**
- Modify: `lib/presentation/widgets/badge_settings_column.dart`

- [ ] **Step 1: Add constructor params and fields**

Tambah di constructor:

```dart
    required this.onPickBackground,
    required this.onRemoveBackground,
    required this.onPreviewCard,
```

Tambah field:

```dart
  final VoidCallback onPickBackground;
  final VoidCallback onRemoveBackground;
  final VoidCallback onPreviewCard;
```

- [ ] **Step 2: Add the section**

Sisipkan setelah slider "Posisi QR Vertikal" (sebelum "Perataan Teks"):

```dart
        const Text(
          'Background Kartu QR',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final preset in BadgeBackgroundPreset.values)
              ChoiceChip(
                label: Text(preset.label),
                selected:
                    config.backgroundBase64 == null &&
                    config.backgroundPreset == preset,
                onSelected: (_) => onUpdateConfig(
                  config.copyWith(
                    backgroundPreset: preset,
                    backgroundBase64: null,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: onPickBackground,
              icon: const Icon(Icons.image_outlined),
              label: const Text('Pilih Gambar'),
            ),
            if (config.backgroundBase64 != null) ...[
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: onRemoveBackground,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Hapus'),
              ),
            ],
          ],
        ),
        Slider(
          value: config.backgroundOpacity,
          min: 0,
          max: 1,
          divisions: 10,
          label: '${(config.backgroundOpacity * 100).round()}%',
          onChanged: (v) =>
              onUpdateConfig(config.copyWith(backgroundOpacity: v)),
        ),
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Transparan', style: TextStyle(fontSize: 12)),
            Text('Pekat', style: TextStyle(fontSize: 12)),
          ],
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: onPreviewCard,
          icon: const Icon(Icons.preview_outlined),
          label: const Text('Preview Kartu'),
        ),
        const SizedBox(height: 16),
```

- [ ] **Step 3: Analyze**

Run: `flutter analyze lib/presentation/widgets/badge_settings_column.dart`
Expected: error karena dua pemanggilan `BadgeSettingsColumn` di screen belum mengisi parameter baru. Ini diperbaiki di Task 6.

- [ ] **Step 4: Commit**

```bash
git add lib/presentation/widgets/badge_settings_column.dart
git commit -m "feat(badge): kontrol background dan tombol preview kartu"
```

---

### Task 6: Wiring di screen + verifikasi akhir

**Files:**
- Modify: `lib/presentation/screens/badge_designer_screen.dart`

- [ ] **Step 1: Add imports**

```dart
import 'package:hadir/core/utils/badge_background.dart';
import 'package:hadir/presentation/widgets/qr_card_preview.dart';
```

- [ ] **Step 2: Add handlers**

```dart
  Future<void> _pickBackground() async {
    try {
      final files = await FilePicker.pickFiles(type: FileType.image);
      if (files.isEmpty) return;
      final bytes = await files.first.readAsBytes();
      if (!mounted) return;
      setState(() {
        _config = _config.copyWith(backgroundBase64: base64Encode(bytes));
      });
      ref.read(badgeConfigProvider.notifier).state = _config;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal memuat background: $e')));
      }
    }
  }

  void _removeBackground() {
    setState(() => _config = _config.copyWith(backgroundBase64: null));
    ref.read(badgeConfigProvider.notifier).state = _config;
  }

  Future<void> _previewCard() async {
    final backgroundBytes = await resolveBackgroundBytes(_config);
    if (!mounted) return;
    await showQrCardPreview(
      context,
      config: _config,
      backgroundBytes: backgroundBytes,
    );
  }
```

- [ ] **Step 3: Pass background to `buildQrPdf`**

Di `_exportQrPdf`, sebelum `buildQrPdf`:

```dart
      final backgroundBytes = await resolveBackgroundBytes(_config);

      final pdfBytes = await buildQrPdf(
        qrPayloads,
        config: _config,
        logoBytes: _logoBytes,
        backgroundBytes: backgroundBytes,
      );
```

- [ ] **Step 4: Pass callbacks to both `BadgeSettingsColumn` instances**

Tambah di kedua pemanggilan (two-pane dan compact):

```dart
                        onPickBackground: _pickBackground,
                        onRemoveBackground: _removeBackground,
                        onPreviewCard: _previewCard,
```

- [ ] **Step 5: Analyze and test**

Run: `flutter analyze`
Expected: hanya 6 lint `info` lama di `stats_pdf_exporter.dart`.

Run: `flutter test`
Expected: All tests passed.

- [ ] **Step 6: End-to-end verification**

Buat file tes sementara `test/tmp_bg_check_test.dart` yang menulis PDF ke `/tmp/bg_check.pdf`:

```dart
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/models/badge_config.dart';
import 'package:hadir/core/utils/qr_pdf_exporter.dart';
import 'package:hadir/domain/models/qr_payload.dart';

const _png =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';

void main() {
  test('write pdf for inspection', () async {
    final bytes = await buildQrPdf(
      [QrPayload(id: 'A', nama: 'Tamu A', instansi: 'Instansi A', noMeja: 'A1')],
      config: const BadgeConfig(backgroundOpacity: 1.0),
      backgroundBytes: base64Decode(_png),
    );
    File('/tmp/bg_check.pdf').writeAsBytesSync(bytes);
  });
}
```

Run lalu hapus file tes:

```bash
flutter test test/tmp_bg_check_test.dart && rm test/tmp_bg_check_test.dart
pdftoppm -png -r 200 /tmp/bg_check.pdf /tmp/bg_check
python3 - <<'EOF'
import cv2, glob
img = cv2.imread(sorted(glob.glob('/tmp/bg_check*.png'))[0])
ok, decoded, _, _ = cv2.QRCodeDetector().detectAndDecodeMulti(img)
print('QR terdekode:', ok, (decoded or [''])[0][:40])
EOF
```

Expected: `QR terdekode: True ...` — membuktikan background (opacity 100%) + alas putih tidak merusak QR.

- [ ] **Step 7: Commit**

```bash
git add lib/presentation/screens/badge_designer_screen.dart
git commit -m "feat(badge): wiring background dan preview kartu di layar desain"
```

---

## Self-Review

**Spec coverage:**
- Model (preset, base64, opacity) → Task 1.
- Aset preset → Task 2.
- Resolusi gambar → Task 2.
- Background per kartu + alas putih QR di `buildQrPdf` → Task 3.
- Preview Kartu via dialog → Task 4.
- Kontrol UI (chip, pilih/hapus gambar, slider, tombol) → Task 5.
- Wiring screen + error handling + verifikasi QR tetap terdekode → Task 6.
- Tes model → Task 1; tes resolver → Task 2; tes ekspor → Task 3.

**Placeholder scan:** tidak ada TBD/TODO; semua step berisi kode/perintah nyata.

**Type consistency:** `BadgeBackgroundPreset`, `backgroundPreset`, `backgroundBase64`, `backgroundOpacity`, `resolveBackgroundBytes`, `backgroundBytes`, `QrCardPreview`, `showQrCardPreview` dipakai konsisten di seluruh task.
