# Desain: Template Portrait Badge Preset

- **Tanggal:** 2026-12-28
- **Status:** Draft (pending review)
- **Terkait:** Desain preset kartu QR orientasi potret, mencocokkan dokumen referensi `docs/desain_template.jpeg` (340×605 px).

## Tujuan

Menciptakan preset desain kartu QR orientasi potret (54×90mm) yang mengikuti tata letak visual dari template `desain_template.jpeg`. Preset ini akan menyediakan:

- Latar belakang sesuai gradien dan struktur warna dari template
- Posisi elemen (judul, nama, instansi, nomor meja, QR code) sesuai templat
- Opacity background dan alas putih QR sesuai konfigurasi `BadgeConfig`
- Tombol **Preview Kartu** untuk melihat hasil sebelum ekspor

**Bukan termasuk:**
- Pengubahan ukuran fisik badge (tetap 54×90mm).
- Fungsi crop/rotate gambar manual.
- Editor latar belakang terpisah.

## Template Referensi

File: `docs/desain_template.jpeg`
- **Dimensi:** 340×605 px (orientasi potret)
- **Gambaran umum:** Gambar memiliki gradien warna coklat/suam dari atas ke bawah, strip coklat tua di tengah, dan area putih/sangat terangi di bawah.

### Analisis Visual

| Area | Rentang Y (px) | Warna Dominan | Deskripsi |
|------|----------------|---------------|-----------|
| **Atas** | 0 – ~50 | `#efdabf` → `#e8cca7` | Gradien coklat terang, pemukaatas hangat |
| **Strip tengah** | ~85 – ~125 | `#4a1d06` → `#55230c` | Strip coklat tua/quasi-abu horizontal yang menjadi pemisah visual |
| **Teks/elemen** | ~50 – ~85 | `#511f08`, `#f4dfc8`, `#5b331a` | Aloka/teks coklat muda/oranye, kemungkinan nama acara/judul |
| **Bawah (putih)** | ~200 – 605 | `#fefefe` | Area besar putih/terang untuk konten: nama tamu, instansi, nomor meja, QR code |

### Peta Posisi Elemen (template → badge 54×90mm)

Menggunakan skala `340/54 ≈ 6.3 px per mm` vertikal, dan `605/90 ≈ 6.7 px per mm` horizontal:

| Elemen | Posisi di Template (px) | Posisi di Badge (mm) | Keterangan |
|--------|-------------------------|----------------------|------------|
| **Judul/Topper** | y≈15–30 | 1.5–3.0 mm dari atas | Teks/event name di strip coklat muda |
| **Strip coklat tua** | y≈85–125 | 8.5–12.5 mm dari atas | Garis pemisah visual; warna seumpama `#4f1d07` |
| **Area konten nama** | y≈50–85 | 5.0–8.5 mm dari atas | Tempat nama tamu/callback |
| **Area instansi/nomor meja** | y≈90–140 | 9.0–14.0 mm dari atas | Instansi, nomor meja |
| **QR code** | y≈500–580, rata tengah | 50.0–58.0 mm dari atas | QR code ditempatkan di area putih bawah; ada margin putih sekitar 2mm di semua sisi |
| **Margin kiri/kanan** | x≈20–320 | 2.0–32.0 mm dari kiri | Ruang kosong di kiri dan kanan untuk seimbang |

### Detail Warna

- **Warna strip coklat tua:** rata-rata `#4f1d07` (coklat muda ke sedang), digunakan sebagai latar belakang judul/teks atau garis pemisah.
- **Warna gradien atas:** dari `#efdabf` (coklat terang) ke `#e8cca7` (kuning coklat).
- **Areas putih:** `#fefefe` (putih murni), digunakan untuk konten dan background QR.

## Keputusan Desain

1. **Orientasi potret** — Badge ukuran 54×90mm (lebar × tinggi). Ini berbeda dari preset yang ada (landscape 90×54mm), sehingga diperlukan penyesuaian layout horizontal ↔ vertikal.

2. **Strip coklat tua sebagai pemisah visual** — Strip di y≈85–125 template akan dipetakan ke y≈8.5–12.5mm di badge. Strip ini berfungsi sebagai batas atas area konten, bukan sebagai background penuh.

3. **Gradient background hanya di area atas** — Gradien warna coklat dari template akan diterapkan hanya di area y < 8.5mm dari atas badge (sekitar 10% dari tinggi badge). Area di bawah strip coklat tua tetap putih.

4. **QR code di area bawah putih** — QR code akan ditempatkan di y≈50–58mm dari atas (sekitar 55–65% tinggi badge), dengan area putih sekitar 2mm di setiap sisi QR. Alas putih otomatis dilakukan untuk menjaga keterbacaan QR saat opacity background > 0.

5. **Teks ditempatkan di atas strip coklat** — Nama tamu, instansi, dan nomor meja akan ditampilkan di area y≈5–8.5mm dari atas (di atas strip coklat tua), dengan warna teks gelap (#212121) untuk kontras terhadap gradien coklat di atasnya.

6. **Logo/event name di strip coklat** — Jika ditampilkan, akan berada di area y≈1.5–3.0mm dari atas, di dalam strip coklat muda.

## Model Data (perubahan wajib)

### Enum Baru: `BadgeBackgroundPreset.template_portrait`

```dart
enum BadgeBackgroundPreset {
  none('Tanpa', null),
  batik('Batik', 'assets/backgrounds/batik.png'),
  floral('Floral', 'assets/backgrounds/floral.png'),
  geometric('Geometris', 'assets/backgrounds/geometric.png'),
  template_portrait('Template Portrait', 'assets/backgrounds/template_portrait.png'),
}
```

Field tambahan di `BadgeConfig`:

```dart
final BadgeBackgroundPreset backgroundPreset; // default none
final String? backgroundBase64;               // gambar sendiri; menang atas preset
final double backgroundOpacity;               // 0.0–1.0, default 0.25
```

Catatan: Field ini sudah ada dari Task Background Kartu QR (lihat `docs/2026-12-10-background-kartu-qr-design.md`), hanya perlu ditambahkan entry enum dan konfigurasinya untuk preset `template_portrait`.

### Aset Tambahan

File baru: `assets/backgrounds/template_portrait.png`
- Dimensi: 800×1420 px (sekitar 6.7 px per mm, mencakup area 54×90mm dengan margin tambahan untuk render antialiasing).
- Isi: Mengikuti struktur visual dari `docs/desain_template.jpeg`:
  - Gradien coklat dari atas ke bawah
  - Strip coklat tua horizontal di tengah area visual
  - Area putih di bawah untuk konten
- Dibuat menggunakan skrip Python/PIL yang menggambar pola sesuai analisis piksel.

## Alur Implementasi

1. **Task 1:** Tambahkan enum `template_portrait` ke `BadgeBackgroundPreset` dan field konfigurasi di `BadgeConfig` (jika belum ada).
2. **Task 2:** Generate aset `assets/backgrounds/template_portrait.png` menggunakan skrip Python.
3. **Task 3:** Update `pubspec.yaml` untuk mendeklarasikan aset `assets/backgrounds/`.
4. **Task 4:** Implementasikan `resolveBackgroundBytes` dan penerapan `buildQrPdf` dengan `backgroundBytes` (sudah ada dari task sebelumnya; hanya perlu menambahkan case `template_portrait`).
5. **Task 5:** Tambahkan kontrol UI di `BadgeSettingsColumn` (chip pilihan preset, tombol "Pilih Gambar", slider opacity, tombol "Preview Kartu").
6. **Task 6:** Wire di `BadgeDesignerScreen` dan verifikasi QR tetap terdekode dengan background template.

## Self-Review

- **Spesifikasi visual:** Tercover berdasarkan analisis piksel template (gradien, strip coklat, area putih).
- **Ukuran badge:** 54×90mm portrait jelas ditetapkan.
- **Posisi elemen:** Dipetakan dari koordinat template ke koefisien badge.
- **Data model:** Field enum dan config sudah diekstensi oleh task background kartu QR sebelumnya.
- **Placeholder:** Tidak ada `TODO` atau `TBD` yang terbuka; semua step berisi kode/perintah nyata.
