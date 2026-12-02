# Hadir — Landing Page

Halaman pemasaran statis untuk aplikasi Android **Hadir**, aplikasi registrasi tamu acara berbasis QR Code yang bekerja 100% offline. Halaman ini menjelaskan produk ke calon pengguna (penyelenggara acara, panitia seminar, calon pengantin) dan mengarahkan mereka ke Play Store.

Tidak ada server, build step, framework, atau database. Cukup dua berkas HTML mandiri.

## Fitur Halaman

- **Hero + CTA** — judul produk, ringkasan nilai, dan tombol "Unduh di Play Store" menuju `https://play.google.com/store/apps/details?id=id.hadir.app`.
- **Enam kartu fitur aplikasi** — offline-first (SQLite lokal), badge & name tag thermal Bluetooth (ESC/POS 58mm/80mm), laporan PDF/CSV per event, multi-event + QR terenkripsi AES-256 anti-duplikat, import/export CSV, backup/restore ZIP.
- **Galeri tangkapan layar** — grid 9:16 dengan enam slot placeholder (belum ada berkas gambar).
- **Halaman kebijakan privasi** (`privacy.html`) — sembilan bagian: data yang dikumpulkan, penyimpanan offline, penggunaan, berbagi, keamanan, hak pengguna, anak-anak, perubahan kebijakan, kontak.
- **Hook analytics opsional** — klik tautan Play Store mengirim event `play_store_click` ke `gtag` *jika* `window.gtag` tersedia. Tidak ada ID Google Analytics yang dipasang di halaman.
- **Responsif** — grid `auto-fit`, tipografi `clamp()`, breakpoint 640px.
- **Font** — Inter dari Google Fonts, dimuat non-blocking (`media="print"` + `onload`), fallback ke font sistem.

## Prasyarat & Instalasi

Tidak ada dependensi yang perlu dipasang. Prasyarat hanya browser modern.

```bash
git clone https://github.com/adahra/buku_tamu_qr.git
cd buku_tamu_qr/landing
```

## Konfigurasi

Tidak ada environment variable, `.env`, atau berkas konfigurasi. Semua nilai (warna, teks, tautan) ditulis langsung di HTML. Nilai yang mungkin perlu disesuaikan saat perilisan:

| Nilai | Lokasi | Keterangan |
|---|---|---|
| URL Play Store | `index.html` — tautan `.btn` dan `script` | ID paket `id.hadir.app` |
| Tautan GitHub | `index.html` — footer | `https://github.com/adahra/buku_tamu_qr` |
| Email dukungan | `index.html`, `privacy.html` | `support@hadir.id` |
| Tanggal kebijakan | `privacy.html` — `.effective-date` | Saat ini "Desember 2025" |

Tidak ada rahasia atau kredensial di repositori ini.

## Cara Menjalankan & Testing

Buka `index.html` langsung di browser (`file://`) — seluruh halaman berfungsi tanpa server.

Untuk pratinjau lewat HTTP lokal (opsional, alat generik — bukan script proyek):

```bash
python3 -m http.server 8000
# buka http://localhost:8000
```

Tidak ada test otomatis, linter, atau CI untuk direktori ini. Verifikasi dilakukan manual: muat halaman di desktop dan lebar mobile, pastikan tautan Play Store, `privacy.html`, GitHub, dan `mailto:` berfungsi, serta kedua halaman tampil tanpa error konsol.

## Struktur Direktori

```
landing/
├── index.html     # Halaman utama: hero, fitur, galeri, footer
├── privacy.html   # Kebijakan privasi
└── README.md
```

Kedua halaman berbagi palet warna dan font yang sama (indigo `#3F51B5`, amber `#FFB300`), tetapi CSS-nya ditulis inline per berkas — tidak ada stylesheet bersama.

## Catatan

- Slot galeri masih berupa `<div class="screenshot placeholder">`; ganti dengan `<img>` berasio 9:16 saat tangkapan layar tersedia.
- `privacy.html` memuat satu `<td>` di dalam `<ul>` (bagian "Penggunaan Data") yang tidak valid secara HTML; browser tetap merendernya, tetapi sebaiknya diganti `<li>`.
