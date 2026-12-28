# Plan: badge position settings (nama, instansi, QR)

Goal: pengguna bisa mengatur posisi vertikal elemen nama, instansi, no meja, dan QR pada kartu badge (preview layar, renderToImage, eksport PDF), melalui slider di BadgeDesignerScreen. Posisi horizontal tetap diatur oleh `textAlign` yang ada (Kiri/Tengah/Kanan); QR horizontal/vertical slider sudah ada, perlu diterapkan juga di `renderToImage` (saat ini diabaikan: QR selalu tengah atas-alur).

## Approach

### Step 1 — BadgeConfig: tambah 3 field posisi vertikal
File: `lib/core/models/badge_config.dart`
- Tambah field dengan default:
  - `final double namaVerticalPercent;` default `0.24`
  - `final double instansiVerticalPercent;` default `0.50`
  - `final double noMejaVerticalPercent;` default `0.64`
  - Semantik: 0 = tepi atas area konten, 1 = elemen di bawah area konten (top-edge positioning), dalam `contentBox` yang di-inset oleh `margins`.
- Tambah parameter `copyWith`: `double? namaVerticalPercent`, `double? instansiVerticalPercent`, `double? noMejaVerticalPercent`.
- Update `==`, `hashCode`, `toString` untuk 3 field baru.
- Tidak menouched `BadgePreset.fromName` (field baru ambil default; preset lama tetap valid).
- Tidak ada field horizontal baru: posisi horizontal pakai `textAlign` yang ada (segmented button Kiri/Tengah/Kanan). Kontingensi: jika pengguna ingin slider horizontal nama/instansi, tambah `*HorizontalPercent` analog QR — satu putaran edit kecil.

### Step 2 — UI: slider posisi nama/instansi/no meja
File: `lib/presentation/widgets/badge_settings_column.dart`
- Setelah slider 'Posisi QR Vertikal', tambah 3 blok slider:
  - 'Posisi Nama' → `config.copyWith(namaVerticalPercent: v)`
  - 'Posisi Instansi' → `config.copyWith(instansiVerticalPercent: v)`
  - 'Posisi No Meja' → `config.copyWith(noMejaVerticalPercent: v)`
  - Setiap slider: min 0, max 1, divisions 10, label `${(v*100).round()}%`, baris label 'Atas / Tengah / Bawah'.
- Slider QR horizontal/vertikal sudah ada; tidak diubah.

### Step 3 — Preview widget: tata letak absolut via Stack + Positioned
File: `lib/presentation/widgets/badge_preview.dart` (`build()`)
- Ganti `Column` anak `Container(padding: EdgeInsets.all(margin))` dengan `Stack` di dalam area konten yang di-inset `margin` (`margin = 8 * scale`).
- Setiap teks (event name fixed vp 0.04; nama/instansi/noMeja pakai field baru): `Positioned(left: margin, right: margin, top: margin + vp * (height - 2*margin), child: Align(alignment: _align(textAlign), child: Text(...)))`. `textAlign.start`→centerLeft, `center`→center, `end`/`right`→centerRight, `justify`→center.
- QR: `Positioned(left: margin, right: margin, top: margin, bottom: margin, child: Align(alignment: Alignment((qrHorizontalPercent-0.5)*2, (qrVerticalPercent-0.5)*2), child: SizedBox(qrSize,qrSize, QrImageView...)))` — geser dari `Expanded` ke Stack, pakai field yang sudah ada.
- `renderToImage()`: sama logika dengan `TextPainter`; x menurut `textAlign`, y = `margin + vp * (height - 2*margin)`, ukuran font sudah dikalikan `pixelRatio`. QR: `drawQrOnCanvas` di `Offset(margin + (hp-0.5)*(contentWidth-qrSize), margin + (vp-0.5)*(contentHeight-qrSize))`, clamp ke dalam content box.

### Step 4 — PDF exporter: posisi nama/instansi/no meja
File: `lib/core/utils/badge_pdf_exporter.dart` (`_buildBadgeWidget`)
- Ganti `pw.Column` children dengan daftar `pw.Positioned(left: margins.left, top: ..., width: contentWidth, child: pw.Align(align: ..., child: pw.Text(...)))` per blok teks, vp dari config baru, event name fixed 0.04.
- QR blok sudah pakai `pw.Align` dengan qrHorizontalPercent/qrVerticalPercent — tidak diubah (sudah benar).
- `pw.Positioned`/`pw.Align` tersedia di `package:pdf/widgets.dart` as `pw`.

### Step 5 — Tes
File baru: `test/badge_config_test.dart`
- Defaults: 0.24 / 0.50 / 0.64; qr 0.5 / 0.8.
- copyWith memperbarui field; `equals` beda saat field beda; kembali ke default sama.
File baru: `test/widgets/badge_settings_column_test.dart` (ringkas)
- Pump `BadgeSettingsColumn`; jumlah `Slider` bertambah 4 → 7; geser slider nama → `onUpdateConfig` terima config dengan `namaVerticalPercent` baru.

## Critical files & anchors
- `lib/core/models/badge_config.dart:45` — konstruktor + copyWith + `==` + hashCode + toString (titik tambah field).
- `lib/presentation/widgets/badge_settings_column.dart:163-283` — bagian slider yang ada; sisipkan 3 slider setelah QR vertikal.
- `lib/presentation/widgets/badge_preview.dart:174-303` — `build()` Column → Stack; `renderToImage` ~baris 56-163 — ukur text via TextPainter, posisi QR.
- `lib/core/utils/badge_pdf_exporter.dart:147-283` — `_buildBadgeWidget` Column → Positioned+Align per blok.
- `lib/core/layout/badge_layout.dart` — `qrPixels`, `contentWidth`, `mmToPt` dipakai ulang; tidak diubah.

## Verification
Working directory: `/home/tovi/Projects/buku_tamu_qr`. Env: `QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn`.
1. `flutter analyze` — harus bersih (tidak ada warning baru).
2. `flutter test --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn` — seluruh suite hijau, termasuk 2 tes baru.
3. New-behavior check (tes baru): `BadgeConfig().namaVerticalPercent == 0.24`; copyWith(0.9) → equals beda; kembali 0.24 → equals asli. Slider test: 7 slider; `onUpdateConfig` menangkap nilai baru.

## Assumptions & contingencies
- Default vertikal (nama 0.24, instansi 0.50, noMeja 0.64) adalah pilihan saya; jika tidak pas, ganti tiga literal di langkah 1 — satu perubahan, tidak merusak versi lama (field nullable-nya double dengan default, state lama yang dimuat akan dapat default saat field baru; provider in-memory, tidak ada penyimpanan berkas yang perlu migrasi).
- Posisi horizontal nama/instansi tidak ditambahkan slider baru (pakai `textAlign` yang ada); kontingensi: tambah `namaHorizontalPercent`/`instansiHorizontalPercent` analog QR jika diminta.
- Thermal renderer (`badge_thermal_renderer.dart`) punya tata letak sendiri (pusat, ESC/POS) — di luar cakupan, tidak diubah; posisi baru hanya berlaku kartu PDF/preview/renderToImage.
- `margins` tetap dijaga sebagai inset area konten; preset bawaan tidak set field baru (mengambil default).