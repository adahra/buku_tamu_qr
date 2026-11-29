# Registrasi Tamu

Aplikasi Flutter Android untuk registrasi tamu berbasis QR Code dengan penyimpanan lokal SQLite (offline-first).

## Fitur Utama

- **Scan QR Code** — Kamera menggunakan `mobile_scanner` untuk membaca QR berisi JSON tamu
- **Form Registrasi** — Input Nama (wajib, min 2 karakter), Instansi (opsional), No. Meja (opsional, numerik), Kehadiran (Ya/Tidak)
- **Pre-fill dari QR** — Data dari QR JSON otomatis mengisi form
- **Penyimpanan Lokal** — Database SQLite via Drift, tidak butuh backend
- **Deteksi Duplikat** — Constraint UNIQUE pada `qr_payload`, tamu yang sama tidak bisa didaftarkan dua kali
- **Riwayat Tamu** — Daftar tamu terurut terbaru, tap untuk melihat detail
- **Ekspor CSV** — Bagikan daftar tamu via share sheet
- **Impor CSV** — Pilih file CSV, parse, generate QR code per tamu, simpan batch
- **Ekspor QR PDF** — Generate PDF A4 berisi QR code tamu (grid 2×3, 6 per halaman)
- **Navigasi Declaratif** — Menggunakan `go_router` untuk routing `/`, `/scan`, `/form`, `/csv-import`, `/guest-detail`
- **State Management** — Riverpod untuk dependency injection dan state

## Prasyarat

- Flutter SDK ≥ 3.13.5 (lihat `pubspec.yaml:environment.sdk`)
- Android Studio / VS Code dengan plugin Flutter & Dart
- Perangkat/emulator Android (minSdk 21+)
- Kamera untuk scanning QR

## Instalasi

```bash
# 1. Install dependencies
flutter pub get

# 2. Generate Drift database code
flutter pub run build_runner build --delete-conflicting-outputs
```

## Menjalankan

```bash
# Debug di perangkat/emulator terhubung
flutter run

# Build APK debug
flutter build apk --debug

# Build APK rilis (butuh signing config di android/app/build.gradle.kts)
flutter build apk --release
```

## Testing

```bash
# Unit & widget test
flutter test

# Analisis statis
flutter analyze
```

## Format QR Code

QR code harus berisi JSON string dengan struktur:

```json
{
  "id": "TAMU-001",
  "nama": "Budi Santoso",
  "instansi": "PT ABC",
  "noMeja": "5",
  "kehadiran": true
}
```

Field `id` wajib (digunakan untuk deteksi duplikat). Field `nama`, `instansi`, `noMeja`, `kehadiran` opsional.

## Konfigurasi

### Android Permissions (`android/app/src/main/AndroidManifest.xml`)

```xml
<uses-permission android:name="android.permission.CAMERA" />
<uses-feature android:name="android.hardware.camera" android:required="true" />
<uses-feature android:name="android.hardware.camera.autofocus" android:required="false" />
```

### Database Schema (`lib/data/database/app_database.dart`)

```dart
class Guests extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get qrPayload => text().unique()();  // JSON string, unique constraint
  TextColumn get nama => text()();
  TextColumn get instansi => text().nullable()();
  TextColumn get noMeja => text().nullable()();
  IntColumn get scannedAt => integer()();  // epoch milliseconds
  IntColumn get createdAt => integer()();  // epoch milliseconds
}
```

## Struktur Direktori Utama

```
lib/
├── main.dart                          # Entry point, ProviderScope + MaterialApp.router
├── core/
│   ├── providers.dart                 # Riverpod providers (db, repo, router, guest list)
│   ├── router/
│   │   └── app_router.dart            # go_router config: /, /scan, /form, /csv-import, /guest-detail
│   └── utils/
│       ├── csv_exporter.dart          # Export GuestModel list ke CSV
│       └── qr_pdf_exporter.dart       # Generate PDF A4 dengan QR codes (grid 2×3)
├── data/
│   ├── database/
│   │   ├── app_database.dart          # Drift database definition
│   │   └── app_database.g.dart        # Generated Drift code
│   └── repositories/
│       └── guest_repository.dart      # CRUD: upsertFromQr, getAll, count
├── domain/models/
│   ├── qr_payload.dart                # QrPayload model + fromJson/toJson/copyWith (id, nama, instansi, noMeja, kehadiran)
│   └── guest.dart                     # GuestModel wrapper (DateTime conversion from epoch ms)
└── presentation/
    ├── screens/
    │   ├── home_screen.dart           # ListView tamu + FAB→Scan, AppBar actions: CSV Export, CSV Import
    │   ├── scan_screen.dart           # MobileScanner + overlay + parse JSON → push /form
    │   ├── form_screen.dart           # Form validasi + simpan + duplicate handling + kehadiran radio
    │   ├── import_screen.dart         # CSV import, template download, QR preview dialog, QR PDF export
    │   └── guest_detail_screen.dart   # Detail tamu: nama, instansi, no_meja, kehadiran, waktu scan, QR payload
    └── widgets/
        └── guest_tile.dart            # List item: nama, instansi, no_meja, waktu scan

test/
├── unit_test.dart                     # Unit tests: QrPayload model
└── widget_test.dart                   # Widget test: HomeScreen build

android/
└── app/src/main/
    ├── AndroidManifest.xml            # Camera permission
    └── kotlin/.../MainActivity.kt     # Standard Flutter MainActivity
```

## Alur Penggunaan

1. **Buka aplikasi** → Halaman Home menampilkan daftar tamu (kosong awalnya)
2. **Tekan FAB "Scan QR"** → Buka kamera, arahkan ke QR code tamu
3. **QR terdeteksi** → Parse JSON, navigasi ke Form dengan data pre-filled
4. **Edit/validasi form** → Nama wajib diisi, No. Meja harus angka jika diisi, pilih Kehadiran
5. **Tekan "Simpan"** →
   - Baru: tampil snackbar hijau "Tamu berhasil disimpan", kembali ke Home
   - Duplikat (id sama): tampil snackbar oranye "Tamu sudah terdaftar", kembali ke Home
6. **Home** → Tampil daftar tamu terbaru di atas
7. **Tap item tamu** → Buka halaman detail lengkap
8. **AppBar Home → Export CSV** → Share sheet untuk file `daftar_tamu.csv`
9. **AppBar Home → Import CSV** → Pilih file CSV, preview, generate QR, simpan batch, export PDF QR

## Format CSV Import

File CSV harus memiliki header (case-insensitive):

```csv
id,nama,instansi,noMeja,kehadiran
TAMU-001,Budi Santoso,PT ABC,5,true
TAMU-002,Siti Rahma,,3,
```

- `id` wajib, unik per baris
- `nama` wajib
- `instansi`, `noMeja`, `kehadiran` opsional
- `kehadiran`: `true`/`false`, `yes`/`no`, `ya`/`tidak`, `1`/`0` (case-insensitive)

Template CSV bisa diunduh dari halaman Import.

## Dependencies Utama

| Package | Versi | Fungsi |
|---------|-------|--------|
| `mobile_scanner` | ^7.5.0 | QR/barcode scanning via camera |
| `drift` | ^2.18.0 | Type-safe SQLite ORM |
| `sqlite3_flutter_libs` | ^0.5.24 | SQLite native libs for Flutter |
| `path_provider` | ^2.1.0 | App documents directory path |
| `path` | ^1.8.0 | Path manipulation |
| `go_router` | ^18.1.4 | Declarative routing |
| `flutter_riverpod` | ^3.1.0 | State management & DI |
| `riverpod_annotation` | ^4.0.0 | Riverpod code generation annotations |
| `intl` | ^0.20.3 | Date formatting (locale id_ID) |
| `csv` | ^8.0.0 | CSV encoding/decoding |
| `file_picker` | ^13.4.1 | Pick CSV file from storage |
| `share_plus` | ^13.3.1 | Share CSV/PDF via system share sheet |
| `qr_flutter` | ^4.1.0 | Generate QR code widget |
| `pdf` | ^3.11.1 | Generate PDF document |
| `flutter_hooks` | ^0.21.4 | Hooks for stateful logic |

Dev dependencies: `drift_dev`, `build_runner`, `custom_lint`, `riverpod_lint`, `flutter_lints`, `riverpod_generator`, `flutter_launcher_icons`.

## Package Info

- **Package name (Android):** `io.github.adahra.registrasi_tamu`
- **MainActivity:** `android/app/src/main/kotlin/io/github/adahra/registrasi_tamu/MainActivity.kt`
- **Min SDK:** 21 (default Flutter)
- **App Icon:** `assets/icon/app_icon.png` (configured via `flutter_launcher_icons`)

## Lisensi

Proyek pribadi / internal. Belum ditentukan lisensi publik.