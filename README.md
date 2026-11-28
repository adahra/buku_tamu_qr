# Registrasi Tamu

Aplikasi Flutter Android untuk registrasi tamu berbasis QR Code dengan penyimpanan lokal SQLite (offline-first).

## Fitur Utama

- **Scan QR Code** — Kamera menggunakan `mobile_scanner` untuk membaca QR berisi JSON tamu
- **Form Registrasi** — Input Nama (wajib, min 2 karakter), Instansi (opsional), No. Meja (opsional, numerik)
- **Pre-fill dari QR** — Data dari QR JSON otomatis mengisi form
- **Penyimpanan Lokal** — Database SQLite via Drift, tidak butuh backend
- **Deteksi Duplikat** — Constraint UNIQUE pada `qr_payload`, tamu yang sama tidak bisa didaftarkan dua kali
- **Riwayat Tamu** — Daftar tamu terurut terbaru
- **Navigasi Declaratif** — Menggunakan `go_router` untuk routing `/` (home), `/scan`, `/form`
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

# Build APK rilis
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
  "noMeja": "5"
}
```

Field `id` wajib (digunakan untuk deteksi duplikat). Field `nama`, `instansi`, `noMeja` opsional.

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
│   └── router/
│       └── app_router.dart            # go_router config: /, /scan, /form
├── data/
│   ├── database/
│   │   ├── app_database.dart          # Drift database definition
│   │   └── app_database.g.dart        # Generated Drift code
│   └── repositories/
│       └── guest_repository.dart      # CRUD: upsertFromQr, getAll, count
├── domain/models/
│   ├── qr_payload.dart                # QrPayload model + fromJson/toJson/copyWith
│   └── guest.dart                     # GuestModel wrapper (DateTime conversion)
└── presentation/
    ├── screens/
    │   ├── home_screen.dart           # ListView tamu + FAB ke scanner
    │   ├── scan_screen.dart           # MobileScanner + overlay + parse JSON
    │   └── form_screen.dart           # Form validasi + simpan + duplicate handling
    └── widgets/
        └── guest_tile.dart            # List item: nama, instansi, no_meja, waktu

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
4. **Edit/validasi form** → Nama wajib diisi, No. Meja harus angka jika diisi
5. **Tekan "Simpan"** →
   - Baru: tampil snackbar hijau "Tamu berhasil disimpan", kembali ke Home
   - Duplikat (id sama): tampil snackbar oranye "Tamu sudah terdaftar", kembali ke Home
6. **Home** → Tampil daftar tamu terbaru di atas

## Dependencies Utama

| Package | Versi | Fungsi |
|---------|-------|--------|
| `mobile_scanner` | ^5.0.0 | QR/barcode scanning via camera |
| `drift` | ^2.18.0 | Type-safe SQLite ORM |
| `sqlite3_flutter_libs` | ^0.5.0 | SQLite native libs for Flutter |
| `path_provider` | ^2.1.0 | App documents directory path |
| `go_router` | ^14.0.0 | Declarative routing |
| `flutter_riverpod` | ^2.5.0 | State management & DI |
| `intl` | ^0.19.0 | Date formatting |

Dev dependencies: `drift_dev`, `build_runner`, `custom_lint`, `riverpod_lint`, `flutter_lints`, `riverpod_generator` (unused, can be removed).

## Package Info

- **Package name (Android):** `io.github.adahra.registrasi_tamu`
- **MainActivity:** `android/app/src/main/kotlin/io/github/adahra/registrasi_tamu/MainActivity.kt`
- **Min SDK:** 21 (default Flutter)

## Lisensi

Proyek pribadi / internal. Belum ditentukan lisensi publik.