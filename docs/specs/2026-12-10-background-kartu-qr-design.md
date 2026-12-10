# Desain: Background Kartu QR

- **Tanggal:** 2026-12-10
- **Status:** Disetujui (menunggu review spec)
- **Terkait:** Ekspor QR PDF (`buildQrPdf`), Desain Badge (`BadgeConfig`)

## Tujuan

Menambahkan gambar background bertema pada tiap kartu QR di hasil **Ekspor QR PDF**, tanpa mengorbankan keterbacaan QR, lengkap dengan tombol **Preview Kartu** untuk melihat hasilnya di aplikasi.

## Ruang Lingkup

Termasuk:
- Konfigurasi background di `BadgeConfig` (preset, gambar sendiri, opacity).
- Penerapan background per kartu di `buildQrPdf`.
- Tombol **Preview Kartu** yang membuka dialog berisi mini-preview kartu QR.
- Tes unit/widget untuk model dan ekspor.

Tidak termasuk:
- Perubahan pada PDF Badge (90×54mm) atau layout badge di luar kartu QR.
- Editor gambar (crop/rotate) untuk background.
- Sinkronisasi background ke perangkat lain (semua tetap lokal).

## Keputusan yang Sudah Disepakati

1. Background diterapkan **per kartu QR** (bukan per halaman A4).
2. Sumber gambar: **preset tema + opsi pilih gambar sendiri**.
3. Keterbacaan: **slider opacity** untuk background **dan alas putih otomatis** di belakang QR.
4. Feedback visual lewat tombol **Preview Kartu** → dialog, bukan preview inline.

## Model Data

`BadgeConfig` (`lib/core/models/badge_config.dart`) mendapat empat anggota baru:

```dart
enum BadgeBackgroundPreset {
  none,      // tanpa background
  batik,     // assets/backgrounds/batik.png
  floral,    // assets/backgrounds/floral.png
  geometric, // assets/backgrounds/geometric.png
}

final BadgeBackgroundPreset backgroundPreset; // default none
final String? backgroundBase64;               // gambar sendiri; menang atas preset
final double backgroundOpacity;               // 0.0–1.0, default 0.25
```

Aturan:
- `copyWith` memakai sentinel untuk `backgroundBase64` agar bisa dihapus eksplisit (pola yang sama dengan `logoBase64`).
- `backgroundOpacity` di-clamp 0–1 saat dipakai, bukan saat disimpan.
- Semua field ikut `==`, `hashCode`, dan `toString`.
- Preset menyediakan `label` (Bahasa Indonesia) dan `assetPath`.

## Aset

- `assets/backgrounds/batik.png`, `floral.png`, `geometric.png` — ornamen halus 800×800 px, ukuran kecil.
- Dideklarasikan di `pubspec.yaml` dengan `assets:`.
- Ketiga file dibuat sebagai ornamen sederhana (skrip Python/PIL sekali jalan) lalu disimpan di repo.

## Resolusi Gambar

Helper baru `lib/core/utils/badge_background.dart`:

```dart
/// Prioritas: gambar sendiri (base64) > preset (rootBundle) > null.
Future<Uint8List?> resolveBackgroundBytes(BadgeConfig config);
```

- `rootBundle` bersifat async, jadi pemanggilan dilakukan di lapisan UI saat ekspor/preview.
- `buildQrPdf` tetap menerima `Uint8List? backgroundBytes` sebagai parameter (murni, mudah dites tanpa binding aset).

## Perubahan Ekspor QR PDF

`buildQrPdf(...)` mendapat parameter opsional `Uint8List? backgroundBytes`; opacity dibaca dari `config.backgroundOpacity`.

Per kartu:

```
pw.Stack(
  children: [
    // 1. Background (jika ada), mengisi seluruh kartu
    pw.Positioned(
      left: 0, top: 0, right: 0, bottom: 0,
      child: pw.Opacity(
        opacity: config.backgroundOpacity,
        child: pw.Image(pw.MemoryImage(backgroundBytes), fit: pw.BoxFit.cover),
      ),
    ),
    // 2. Konten kartu (logo, nama, instansi, meja)
    ...,
    // 3. QR dengan alas putih
    pw.Container(
      color: PdfColors.white,
      padding: const pw.EdgeInsets.all(2),
      child: pw.BarcodeWidget(...),
    ),
  ],
)
```

- Kartu tetap memiliki border dan border-radius seperti sekarang.
- Background di-clip mengikuti bentuk kartu (`pw.ClipRRect`).
- QR selalu berada di alas putih, terlepas dari opacity background.

## UI

Di `badge_settings_column.dart`, section baru **"Background Kartu QR"**:

- Chip preset: Tanpa, Batik, Floral, Geometris.
- Tombol **"Pilih Gambar"** (galeri via `file_picker`) dan **"Hapus Gambar"** bila ada gambar sendiri.
- Slider **Opacity** (`0.0`–`1.0`, label persen).
- Tombol **"Preview Kartu"** (OutlinedButton dengan ikon `preview`).

### Tombol Preview Kartu

- Membuka `showDialog` berisi `QrCardPreview` (ukuran mini, mis. 280×240), dengan data contoh: nama "Nama Tamu", instansi "Instansi", meja "A1", dan QR contoh.
- Dialog punya tombol **Tutup**.
- `QrCardPreview` adalah widget baru di `presentation/widgets/` yang meniru tata letak kartu QR PDF: background + opacity, teks, QR di alas putih.
- Preview memakai config aktif sehingga perubahan preset/gambar/opacity langsung terlihat saat dialog dibuka ulang.

## Penanganan Error

- Gagal memuat aset preset → `debugPrint` dan lanjut tanpa background (ekspor tidak boleh gagal karena background).
- Gagal memilih/mendekode gambar → snackbar "Gagal memuat background".
- Base64 tidak valid → diabaikan (sama seperti logo).

## Tes

- `test/badge_pdf_exporter_test.dart` atau file baru `test/badge_background_test.dart`:
  - Default: `backgroundPreset == none`, `backgroundOpacity == 0.25`.
  - `copyWith` dapat mengubah dan menghapus `backgroundBase64`.
  - Equality/hashCode memperhitungkan field background.
- `test/qr_pdf_exporter_test.dart`:
  - `buildQrPdf` dengan `backgroundBytes` menghasilkan PDF valid.
  - Opacity 1.0 dan 0.0 tetap menghasilkan PDF valid.

## Kriteria Penerimaan

- [ ] Background tampil per kartu di hasil Ekspor QR PDF.
- [ ] Preset dan gambar sendiri dapat dipilih; gambar sendiri menang atas preset.
- [ ] Slider opacity mengubah kepekatan background.
- [ ] QR pada kartu hasil ekspor tetap dapat didekode (diuji dengan OpenCV) pada opacity default dan maksimum.
- [ ] Tombol Preview Kartu menampilkan dialog mini-preview sesuai config aktif.
- [ ] `flutter analyze` bersih (selain lint lama) dan `flutter test` lulus.
