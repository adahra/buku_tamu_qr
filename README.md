# Hadir — Registrasi Tamu QR

Aplikasi Flutter Android untuk registrasi tamu acara berbasis QR Code dengan penyimpanan lokal SQLite (**offline-first**). Tidak memerlukan server maupun koneksi internet: seluruh data tersimpan di perangkat. Cocok untuk acara satu-perangkat dengan 100–1.000 tamu.

---

## Fitur Utama

- **Scan QR Code** — Baca QR tamu via kamera (`mobile_scanner`), mendukung payload JSON biasa maupun terenkripsi.
- **Mode Kiosk** — Tamu melakukan scan dan mengisi form sendiri; layar kembali otomatis setelah satu scan.
- **Form Registrasi** — Nama (wajib), Instansi, No. Meja, Kehadiran, dan custom fields dinamis dari QR; data ter-prefill.
- **Deteksi Duplikat** — Dicek berdasarkan `idUnik` (fallback `qrPayload`); tamu yang sama diperbarui, bukan digandakan.
- **Daftar Tamu** — Search, filter (kehadiran, tanggal, no. meja), urutkan (nama/instansi/meja/waktu), paginasi, tampilan list/grid.
- **Multi-select** — Hapus massal, ekspor terpilih, dan tandai hadir sekaligus.
- **Dashboard Statistik** — Total, hadir/tidak hadir, rate kehadiran, tamu hari ini/minggu ini, instansi unik, jam tersibuk, breakdown per instansi.
- **Desain Badge** — Kustomisasi field, ukuran QR, logo, warna, dan preset; ekspor PDF badge.
- **Ekspor/Impor CSV** — Ekspor semua atau sesuai filter, impor dengan preview, serta unduh template.
- **Ekspor PDF QR** — PDF A4 berisi QR tamu (grid 2×3, 6 per halaman) dan laporan statistik PDF.
- **Backup / Restore** — Backup seluruh data ke JSON dan restore atomik dari file backup.
- **Menu Alat** — Konversi CSV (daftar tempat duduk / CSV lain → CSV impor) dan ekstraksi gambar kartu dari PDF menjadi JPG per kartu; keduanya offline.
- **PIN Gate** — Aksi sensitif dilindungi PIN (default `123456`, dapat diganti).
- **Responsif** — `NavigationBar` pada ponsel, `NavigationRail` pada layar lebar.
- **Dukungan Enkripsi QR** — Payload QR dienkripsi AES-256-CBC (`encrypt`).

---

## Prasyarat

| Kebutuhan | Keterangan |
|-----------|-----------|
| Flutter SDK | `^3.14.0` (Flutter ≥ 3.50, Dart 3.14) |
| Android Studio / VS Code | Plugin Flutter & Dart terpasang |
| Perangkat / Emulator Android | Kamera diperlukan untuk scan QR |
| Java | 17+ (dipakai Gradle & CI) |

Proyek ini saat ini hanya menargetkan **Android**.

---

## Instalasi

```bash
# 1. Clone repositori
git clone https://github.com/adahra/buku_tamu_qr.git && cd buku_tamu_qr

# 2. Install dependencies
flutter pub get

# 3. Generate kode Drift (database)
flutter pub run build_runner build --delete-conflicting-outputs
```

---

## Konfigurasi

Proyek ini **tidak menggunakan file `.env`**, tetapi kunci enkripsi QR wajib diberikan saat build lewat `--dart-define` (lihat bagian [Build dengan Kunci Enkripsi QR](#build-dengan-kunci-enkripsi-qr)). Konfigurasi yang relevan:

- **Izin kamera** — dideklarasikan di `android/app/src/main/AndroidManifest.xml` (`android.permission.CAMERA`).
- **Signing rilis** — opsional, dibaca dari `android/key.properties` (berisi `keyAlias`, `keyPassword`, `storeFile`, `storePassword`). Tanpa file tersebut, build rilis memakai signing debug.
- **PIN aplikasi** — disimpan di tabel `AppSettings` (key `app_pin`), default `123456`; ganti melalui menu **Lainnya → Ubah PIN**.

---

## Menjalankan & Testing

```bash
# Debug di perangkat/emulator terhubung
flutter run

# Build APK (QR_ENCRYPTION_KEY wajib, lihat bagian berikutnya)
KEY=$(echo "tambak306" | sha256sum | cut -c1-32)

flutter build apk --debug --dart-define=QR_ENCRYPTION_KEY="$KEY"
flutter build apk --release --dart-define=QR_ENCRYPTION_KEY="$KEY"                # Butuh signing config untuk rilis
flutter build apk --release --dart-define=QR_ENCRYPTION_KEY="$KEY" --split-per-abi # Split per ABI (dipakai CI)

# Kualitas kode
flutter analyze                            # Static analysis (lints)
flutter test --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn  # Unit + widget tests (9 file test)
flutter test --coverage --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn  # Coverage report (lcov.info)
dart format .                              # Format kode
```

**CI/CD:** `.github/workflows/release.yml` berjalan saat push tag `v*` atau manual. Urutannya: format check → `flutter analyze --fatal-infos` → `flutter test` → build APK `--split-per-abi` → buat GitHub Release (khusus tag) dan upload APK.

---

## Build dengan Kunci Enkripsi QR

Enkripsi payload QR (AES-256-CBC) memakai kunci 32 byte yang dibaca dari
`String.fromEnvironment('QR_ENCRYPTION_KEY')`. Kunci **tidak** punya nilai default,
jadi build tanpa `--dart-define` akan gagal (`assert(key.bytes.length == 32)`) atau
menghasilkan QR yang tidak bisa didekripsi.

### 1. Generate kunci dari sha256sum

Ambil **32 karakter pertama** dari hash SHA-256 (64 hex char → 32 byte UTF-8):

```bash
echo "tambak306" | sha256sum
# contoh keluaran: 4f1d...<64 hex>  -
```

Potong otomatis dengan `cut`:

```bash
KEYS=$(echo "tambak306" | sha256sum | cut -c1-32)
echo "$KEYS"               # 32 karakter
echo -n "$KEYS" | wc -c    # harus 32
```

`sha256sum` mengikuti output standar (hash + dua spasi + `-`); simpan hanya 32
karakter awal, tanpa spasi maupun tanda `-`.

### 2. Build dengan kunci tersebut

```bash
KEY=$(echo "tambak306" | sha256sum | cut -c1-32)

# Debug
flutter build apk --debug --dart-define=QR_ENCRYPTION_KEY="$KEY"

# Release (butuh signing config di android/key.properties)
flutter build apk --release --dart-define=QR_ENCRYPTION_KEY="$KEY"

# Release split per ABI
flutter build apk --release --split-per-abi --dart-define=QR_ENCRYPTION_KEY="$KEY"
```

Menjalankan langsung dari source:

```bash
flutter run --dart-define=QR_ENCRYPTION_KEY="$(echo "tambak306" | sha256sum | cut -c1-32)"
```

### 3. Catatan

- Kunci **harus sama** antara generator QR dan aplikasi pemindai; kunci berbeda →
  payload terenkripsi gagal didekripsi (`FormatException` / padding error).
- Mengganti frasa `tambak306` berarti membuat kunci baru: QR lama tidak lagi terbaca.
  Simpan frasa/kunci di tempat aman dan catat versi kunci yang dipakai per acara.
- QR berisi JSON biasa (tanpa enkripsi) tetap bisa dipindai; kunci hanya dipakai untuk
  payload terenkripsi.
- CI (`.github/workflows/release.yml`) membaca kunci dari repository secret
  `QR_ENCRYPTION_KEY`; isi secret dengan 32 karakter hasil perintah di atas.

---

## Alat (Lainnya → Alat)

Dua alur yang sebelumnya hanya lewat skrip di komputer, sekarang jalan di perangkat.

### Konversi CSV

1. Pilih berkas `.csv`. Format tempat duduk (blok `MEJA n`) dikenali otomatis.
2. Format lain → pilih kolom `nama` (wajib), `instansi`, `no. meja`, `kehadiran`; `id` dibuat `TAMU-001`, `TAMU-002`, … (prefix bisa diubah).
3. Pratinjau 5 baris + jumlah baris, lalu **Ekspor & Bagikan** atau **Simpan ke folder**.
4. **Buka Impor CSV** untuk langsung memakai berkas hasil.

Keluaran memakai header `id,nama,instansi,noMeja,kehadiran` — sama dengan importer aplikasi.

### Ekstraksi Gambar Kartu

1. Pilih berkas `.pdf` berisi banyak kartu.
2. Aplikasi merender halaman, mencari **selokan putih** antar kartu, lalu menghitung grid (fallback 2×5 bila selokan tidak terdeteksi). Baris/kolom bisa dikoreksi manual di layar.
3. Atur DPI (150/250/300, default 250) dan prefix nama, lalu **Potong Semua**.
4. Hasil: `kartu_001_<PREFIX>.jpg`, `kartu_002_…` di folder app; **Bagikan semua** atau **Simpan ke folder**.

Batasan: grid dihitung dari ruang kosong hasil render, bukan dari objek vektor PDF, jadi PDF dengan latar berwarna atau kartu yang saling menempel bisa perlu koreksi manual. Nama kartu tidak diambil dari teks PDF (tanpa OCR). Build memerlukan unduhan binary PDFium sekali saat `pub get`/build (dari GitHub), jadi build offline butuh cache.

## Format QR Code

QR dapat berisi **JSON string** biasa:

```json
{
  "id": "TAMU-001",
  "idUnik": "uuid-001",
  "nama": "Budi Santoso",
  "instansi": "PT ABC",
  "noMeja": "5",
  "kehadiran": true,
  "customFields": { "email": "budi@abc.id" }
}
```

atau payload **terenkripsi** AES-256-CBC dengan format `<ivBase64>:<cipherBase64>` (deteksi otomatis sebelum parsing).

- `id` — **wajib**
- `idUnik`, `nama`, `instansi`, `noMeja`, `kehadiran`, `customFields` — opsional (pre-fill form)

---

## Format CSV

**Ekspor** menggunakan header: `id,nama,instansi,no_meja,scanned_at`.

**Impor** (header case-insensitive, `noMeja` dinormalisasi menjadi `nomeja`):

```csv
id,nama,instansi,noMeja,kehadiran
1,Budi Santoso,PT. Maju Jaya,A1,Ya
2,Siti Rahayu,CV. Sejahtera,B2,Tidak
3,Ahmad Fauzi,Perusahaan ABC,C3,Ya
```

- `id` dan `nama` — **wajib**
- `instansi`, `noMeja`, `kehadiran` — opsional
- Nilai `kehadiran` yang diterima: `true`/`false`, `yes`/`no`, `ya`/`tidak`, `1`/`0` (case-insensitive)
- Template dapat diunduh langsung dari halaman **Impor CSV**

---

## Alur Penggunaan

```
Buka Aplikasi (Home)
  └─► FAB "Scan QR" / ikon "Mode Kiosk" → Kamera aktif
        └─► QR terdeteksi → Form pre-filled
              ├─► [Simpan] Baru      → Snackbar sukses → Kembali ke Home
              └─► [Simpan] Duplikat  → Snackbar "Tamu sudah terdaftar" → data diperbarui

Home
  ├─► Search / Filter / Urutkan / Paginasi
  ├─► Long-press → multi-select → Hapus / Ekspor / Tandai Hadir
  ├─► Swipe item → Hapus
  └─► Tab "Statistik" → Dashboard + ekspor PDF
      Tab "Lainnya"   → Impor/Ekspor CSV, Backup/Restore, Desain Badge, Ubah PIN, Bantuan
```

---

## Struktur Direktori Utama

```
lib/
├── main.dart                          # Entry point: ProviderScope + MaterialApp.router
├── core/
│   ├── providers.dart                 # Riverpod providers + invalidateGuestLists()
│   ├── constants/                     # app_info.dart, breakpoints.dart
│   ├── layout/badge_layout.dart       # Tata letak elemen badge
│   ├── models/                        # badge_config.dart, filter_params.dart
│   ├── router/app_router.dart         # go_router: shell /, /stats, /more + route modal
│   ├── services/file_service.dart     # Wrapper I/O file
│   └── utils/                         # backup, PDF (QR/badge/stats), CSV, crypto, QR layout, help
├── data/
│   ├── database/app_database.dart     # Drift schema v5 (Guests, AppSettings) + migrasi
│   └── repositories/guest_repository.dart  # Query, upsert, bulk, stats, PIN, backup/restore
├── domain/models/                     # qr_payload.dart, guest.dart
└── presentation/
    ├── screens/                       # home, scan, kiosk, form, import, stats, badge designer,
    │                                  # guest detail, more, pin change, help, main navigation
    └── widgets/                       # Komponen UI per fitur

test/                                  # 9 file: unit, repository, providers, migrasi DB,
                                       # backup, badge preset, help, lifecycle scan, widget
android/                               # AndroidManifest (kamera) + Gradle (namespace id.hadir.app)
.github/workflows/release.yml          # CI build & rilis APK
assets/                                # Ikon & aset brand
```

---

## Skema Database (Drift, versi 5)

**Tabel `Guests`:**

| Kolom | Tipe | Keterangan |
|-------|------|-----------|
| `id` | INTEGER | Auto-increment primary key |
| `qr_payload` | TEXT UNIQUE | JSON string QR — kunci duplikat |
| `nama` | TEXT | Nama tamu |
| `instansi` | TEXT? | Instansi/organisasi (nullable) |
| `no_meja` | TEXT? | Nomor meja (nullable) |
| `kehadiran` | BOOLEAN? | Status kehadiran (nullable) |
| `scanned_at` | INTEGER | Epoch milliseconds waktu scan |
| `created_at` | INTEGER | Epoch milliseconds waktu dibuat |
| `custom_fields` | TEXT | JSON field tambahan (default `'{}'`) |
| `id_unik` | TEXT? | Identifier unik untuk dedup (nullable) |

**Tabel `AppSettings`:** `key` (primary key) + `value` — menyimpan PIN dan pengaturan lain.

Migrasi bertahap tersedia untuk versi 1→5 (`MigrationStrategy.onUpgrade`).

---

## Dependencies Utama

| Package | Versi | Fungsi |
|---------|-------|--------|
| `mobile_scanner` | ^7.5.0 | Scan QR/barcode via kamera |
| `permission_handler` | ^13.0.2 | Izin kamera |
| `drift` | ^2.18.0 | Type-safe SQLite ORM |
| `sqlite3_flutter_libs` | ^0.6.0+eol | Native SQLite untuk Flutter |
| `path_provider` / `path` | ^2.1.0 / ^1.8.0 | Lokasi & manipulasi path database |
| `go_router` | ^18.1.4 | Routing deklaratif |
| `flutter_riverpod` / `riverpod_annotation` | ^3.1.0 / ^4.0.0 | State management & DI |
| `intl` | ^0.20.3 | Format tanggal (locale `id_ID`) |
| `csv` | ^8.0.0 | Encode/decode CSV |
| `file_picker` | ^13.4.1 | Pilih file CSV |
| `share_plus` | ^13.3.1 | Share CSV/PDF/backup via system sheet |
| `qr_flutter` / `pdf` | ^4.1.0 / ^3.11.1 | Render QR & dokumen PDF |
| `encrypt` | ^5.0.3 | Enkripsi payload QR (AES-256-CBC) |
| `flutter_hooks` | ^0.21.4 | Hooks untuk stateful logic |

**Dev:** `drift_dev`, `build_runner`, `flutter_lints`, `flutter_launcher_icons`.

---

## Info Paket Android

| Item | Nilai |
|------|-------|
| Application ID / Namespace | `id.hadir.app` |
| Nama aplikasi | `Hadir` |
| Min SDK | default Flutter (`flutter.minSdkVersion`) |
| Compile SDK | 37 |
| Java / Kotlin JVM target | 17 |
| App icon | `assets/brand/app_icon.png` |
| Adaptive icon | foreground `assets/brand/app_icon_foreground.png`, background `#3F51B5` |

---

## Lisensi

Proyek internal. Belum ditentukan lisensi publik.
