# Registrasi Tamu

Aplikasi Flutter Android untuk registrasi tamu berbasis QR Code dengan penyimpanan lokal SQLite (**offline-first**). Tidak memerlukan server atau koneksi internet — semua data tersimpan di perangkat.

---

## Fitur Utama

- **Scan QR Code** — Baca QR berisi JSON data tamu via kamera (`mobile_scanner`)
- **Form Registrasi** — Input Nama (wajib), Instansi, No. Meja, dan Kehadiran (Ya/Tidak), dengan data pre-fill dari QR
- **Deteksi Duplikat** — Constraint `UNIQUE` pada `qr_payload`; tamu yang sama tidak bisa didaftarkan dua kali
- **Riwayat Tamu** — Daftar tamu terurut terbaru, tap untuk melihat detail lengkap
- **Ekspor CSV** — Bagikan daftar tamu via share sheet sebagai file `daftar_tamu.csv`
- **Impor CSV** — Pilih file CSV, preview QR per tamu, simpan batch, lalu ekspor PDF QR
- **Ekspor PDF QR** — Generate PDF A4 berisi QR code tamu (grid 2×3, 6 per halaman)
- **State Management** — Riverpod untuk dependency injection dan reactive state

---

## Prasyarat

| Kebutuhan | Keterangan |
|-----------|-----------|
| Flutter SDK | ≥ 3.13.5 (Dart ≥ 3) |
| Android Studio / VS Code | Plugin Flutter & Dart terpasang |
| Perangkat / Emulator Android | Min SDK 21+, kamera (untuk scan QR) |
| Java | 17+ (untuk build Android) |

---

## Instalasi

```bash
# 1. Clone repositori
git clone https://github.com/adahra/expert-dollop.git && cd registrasi_tamu

# 2. Install dependencies
flutter pub get

# 3. Generate kode Drift (database) dan Riverpod
flutter pub run build_runner build --delete-conflicting-outputs
```

---

## Menjalankan Aplikasi

```bash
# Debug di perangkat/emulator terhubung
flutter run

# Build APK debug
flutter build apk --debug

# Build APK rilis (butuh signing config — lihat android/app/build.gradle.kts)
flutter build apk --release

# Build APK rilis, split per ABI (arm64, arm32, x86_64)
flutter build apk --release --split-per-abi
```

---

## Testing & Analisis

```bash
# Unit & widget test
flutter test

# Analisis statis (lint)
flutter analyze

# Format kode
dart format .
```

---

## CI/CD

Workflow GitHub Actions (`.github/workflows/release.yml`) otomatis berjalan saat push tag `v*` atau dipicu manual:

1. Analyze → Test → Build release APK (`--split-per-abi`)
2. Buat GitHub Release dan upload file APK

---

## Format QR Code

QR harus berisi **JSON string** dengan struktur:

```json
{
  "id": "TAMU-001",
  "nama": "Budi Santoso",
  "instansi": "PT ABC",
  "noMeja": "5",
  "kehadiran": true
}
```

- `id` — **wajib**, digunakan sebagai kunci deteksi duplikat
- `nama`, `instansi`, `noMeja`, `kehadiran` — opsional (pre-fill form)

---

## Format CSV Import

Header CSV bersifat case-insensitive:

```csv
id,nama,instansi,noMeja,kehadiran
TAMU-001,Budi Santoso,PT ABC,5,true
TAMU-002,Siti Rahma,,3,
```

- `id` dan `nama` — **wajib**
- `instansi`, `noMeja`, `kehadiran` — opsional
- Nilai `kehadiran` yang diterima: `true`/`false`, `yes`/`no`, `ya`/`tidak`, `1`/`0` (case-insensitive)
- Template CSV dapat diunduh dari halaman Import

---

## Alur Penggunaan

```
Buka Aplikasi (Home)
  └─► FAB "Scan QR" → Kamera aktif
        └─► QR terdeteksi → Form pre-filled
              ├─► [Simpan] Baru      → Snackbar hijau ✓ → Kembali ke Home
              └─► [Simpan] Duplikat  → Snackbar oranye ⚠ → Kembali ke Home

Home AppBar
  ├─► Export CSV → Share sheet (daftar_tamu.csv)
  └─► Import CSV → Pilih file → Preview QR → Simpan batch → (Opsional) Export PDF QR
```

---

## Struktur Direktori Utama

```
lib/
├── main.dart                          # Entry point: ProviderScope + MaterialApp.router
├── core/
│   ├── providers.dart                 # Riverpod providers (db, repo, router, guest list)
│   ├── router/
│   │   └── app_router.dart            # go_router: /, /scan, /form, /csv-import, /guest-detail
│   └── utils/
│       ├── csv_exporter.dart          # Export GuestModel list ke CSV
│       └── qr_pdf_exporter.dart       # Generate PDF A4 QR grid 2×3
├── data/
│   ├── database/
│   │   ├── app_database.dart          # Drift schema (Guests table)
│   │   └── app_database.g.dart        # Generated Drift code
│   └── repositories/
│       └── guest_repository.dart      # upsertFromQr, getAll, count
├── domain/models/
│   ├── qr_payload.dart                # QrPayload: id, nama, instansi, noMeja, kehadiran
│   └── guest.dart                     # GuestModel wrapper (epoch ms → DateTime)
└── presentation/
    ├── screens/
    │   ├── home_screen.dart           # ListView tamu + FAB + AppBar actions
    │   ├── scan_screen.dart           # MobileScanner + JSON parser → /form
    │   ├── form_screen.dart           # Form validasi, simpan, duplicate handling
    │   ├── import_screen.dart         # CSV import, QR preview dialog, PDF export
    │   └── guest_detail_screen.dart   # Detail lengkap tamu
    └── widgets/
        └── guest_tile.dart            # Card/ListTile item tamu

test/
├── unit_test.dart                     # Unit tests: QrPayload, GuestModel, CSV exporter
└── widget_test.dart                   # Widget test: HomeScreen build

android/
└── app/src/main/
    ├── AndroidManifest.xml            # CAMERA permission + hardware features
    └── kotlin/.../MainActivity.kt     # Standard Flutter MainActivity

.github/
└── workflows/
    └── release.yml                    # CI: analyze → test → build APK → GitHub Release
```

---

## Skema Database (Drift)

| Kolom | Tipe | Keterangan |
|-------|------|-----------|
| `id` | INTEGER | Auto-increment primary key |
| `qr_payload` | TEXT UNIQUE | JSON string QR — kunci duplikat |
| `nama` | TEXT | Nama tamu |
| `instansi` | TEXT? | Instansi/organisasi (nullable) |
| `no_meja` | TEXT? | Nomor meja (nullable) |
| `scanned_at` | INTEGER | Epoch milliseconds waktu scan |
| `created_at` | INTEGER | Epoch milliseconds waktu dibuat |

---

## Dependencies Utama

| Package | Versi | Fungsi |
|---------|-------|--------|
| `mobile_scanner` | ^7.5.0 | Scan QR/barcode via kamera |
| `drift` | ^2.18.0 | Type-safe SQLite ORM |
| `sqlite3_flutter_libs` | ^0.5.24 | Native SQLite libs untuk Flutter |
| `path_provider` | ^2.1.0 | Path direktori dokumen aplikasi |
| `path` | ^1.8.0 | Manipulasi path file |
| `go_router` | ^18.1.4 | Routing deklaratif |
| `flutter_riverpod` | ^3.1.0 | State management & DI |
| `riverpod_annotation` | ^4.0.0 | Anotasi code generation Riverpod |
| `intl` | ^0.20.3 | Format tanggal (locale `id_ID`) |
| `csv` | ^8.0.0 | Encode/decode CSV |
| `file_picker` | ^13.4.1 | Pilih file CSV dari storage |
| `share_plus` | ^13.3.1 | Share CSV/PDF via system sheet |
| `qr_flutter` | ^4.1.0 | Generate widget QR code |
| `pdf` | ^3.11.1 | Generate dokumen PDF |
| `encrypt` | ^5.0.3 | Enkripsi data |
| `flutter_hooks` | ^0.21.4 | Hooks untuk stateful logic |

**Dev:** `drift_dev`, `build_runner`, `riverpod_generator`, `flutter_lints`, `flutter_launcher_icons`

---

## Info Paket Android

| Item | Nilai |
|------|-------|
| Package name | `io.github.adahra.registrasi_tamu` |
| Min SDK | 21 (default Flutter) |
| App Icon | `assets/icon/app_icon.png` |
| Adaptive icon bg | `#5E35B1` (deep purple) |

---

## Lisensi

Proyek pribadi / internal. Belum ditentukan lisensi publik.
