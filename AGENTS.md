# AGENTS.md — Registrasi Tamu (Flutter Android)

## Ringkasan Proyek & Tech Stack

Aplikasi Flutter Android untuk registrasi tamu via QR Code (offline-first). QR berisi JSON `{id, nama?, instansi?, noMeja?, kehadiran?}`, form pre-filled, simpan ke SQLite (Drift), deteksi duplikat via unique constraint. Fitur tambahan: enkripsi payload QR (AES-256-CBC), ekspor/impor CSV, generate PDF QR code, detail tamu.

**Stack:** Flutter 3.13+, Dart 3, `mobile_scanner` (QR), `drift` + `sqlite3_flutter_libs` (DB), `go_router` (navigasi), `flutter_riverpod` + `riverpod_annotation` (DI/state), `intl` (format tanggal), `csv` + `file_picker` + `share_plus` (CSV import/export), `pdf` + `qr_flutter` (PDF QR export), `encrypt` (AES-256-CBC), `flutter_hooks`.

## Arsitektur & Struktur Direktori

```
lib/
├── main.dart                      # Entry: ProviderScope + MaterialApp.router
├── core/
│   ├── providers.dart             # Riverpod providers: db, repo, router, guestList
│   ├── router/
│   │   └── app_router.dart        # GoRouter: /, /scan, /form, /csv-import, /guest-detail
│   └── utils/
│       ├── csv_exporter.dart      # Export GuestModel list ke CSV string
│       ├── qr_crypto.dart         # AES-256-CBC encrypt/decrypt QR payload (format: ivBase64:cipherBase64)
│       └── qr_pdf_exporter.dart   # Generate PDF A4 dengan QR codes (grid 2×3, 6/halaman)
├── data/
│   ├── database/
│   │   ├── app_database.dart      # Drift schema: Guests(id, qrPayload UNIQUE, nama, instansi, noMeja, scannedAt, createdAt)
│   │   └── app_database.g.dart    # Generated Drift code (build_runner) — JANGAN EDIT MANUAL
│   └── repositories/
│       └── guest_repository.dart  # upsertFromQr(QrPayload), getAll(limit,offset), count()
├── domain/models/
│   ├── qr_payload.dart            # QrPayload: id, nama?, instansi?, noMeja?, kehadiran? + fromJson/toJson/copyWith/isValid
│   └── guest.dart                 # GuestModel: wraps Drift row, DateTime conversion (epoch ms)
└── presentation/
    ├── screens/
    │   ├── home_screen.dart       # ConsumerWidget: AsyncValue<List<GuestModel>>, ListView + FAB→/scan, AppBar: export/import CSV, Dismissible swipe-to-delete
    │   ├── scan_screen.dart       # MobileScannerController, WidgetsBindingObserver lifecycle, onDetect→parse JSON→push /form
    │   ├── form_screen.dart       # FormState, validasi, simpan, kehadiran radio, duplicate snackbar, invalidate filtered providers
    │   ├── import_screen.dart     # CSV pick, parse, QR preview dialog, batch save, PDF export, invalidate filtered providers
    │   ├── badge_designer_screen.dart # Desain badge, ekspor PDF badge + PDF QR code (grid 2×3)
    │   ├── stats_screen.dart      # Statistik kehadiran, auto-refresh via guestListProvider watch
    │   └── guest_detail_screen.dart # Detail tamu + QR payload
    └── widgets/
        └── guest_tile.dart        # Card/ListTile: nama, instansi, noMeja, waktu scan (tanpa delete button)
test/
├── unit_test.dart                 # QrPayload, GuestModel, exportGuestsToCsv tests
└── widget_test.dart               # HomeScreen build test

android/
├── app/src/main/AndroidManifest.xml  # CAMERA permission + hardware features
└── app/build.gradle.kts              # namespace io.github.adahra.registrasi_tamu, minSdk=flutter.default

.github/workflows/release.yml     # CI: analyze → test → build APK --split-per-abi → GitHub Release
```

**Pola Data Flow:**
```
QR Scan → (decrypt jika terenkripsi) → QrPayload.fromJson()
→ FormScreen (pre-filled) → validate → GuestRepository.upsertFromQr()
→ Drift insert (onConflict: return existing) → pop → invalidate filteredGuestListProvider/filteredGuestCountProvider/guestListProvider

CSV Import → parse → list QrPayload → preview QR dialog → batch upsertFromQr
→ invalidate filtered providers → PDF export (opsional) → share sheet

Swipe Delete → GuestRepository.delete(id) → invalidate filtered providers
```

## Perintah Build, Run, & Test

```bash
# Dependencies & codegen
flutter pub get
flutter pub run build_runner build --delete-conflicting-outputs

# Development
flutter run                              # Debug di device/emulator

# Build
flutter build apk --debug
flutter build apk --release              # Butuh signing config di build.gradle.kts
flutter build apk --release --split-per-abi  # Split per ABI (dipakai CI)

# Quality
flutter analyze                          # Static analysis (lints)
flutter test                             # Unit + widget tests
flutter test --coverage                  # Coverage report (lcov.info)
dart format .                            # Format kode
```

## Konvensi & Aturan Penulisan Kode

### Umum
- **Bahasa:** Dart 3, null-safety wajib, `analysis_options.yaml` = `flutter_lints` (strict).
- **Format:** `dart format .` sebelum commit.
- **Naming:** `lowerCamelCase` variabel/fungsi, `UpperCamelCase` class/type, `snake_case` file & package.
- **Imports:** Urut: `dart:*`, `package:flutter/*`, `package:<pub_deps>`, `package:registrasi_tamu/*`.
- **Widget:** Prefer `const` constructor, `ConsumerWidget`/`ConsumerStatefulWidget` untuk Riverpod.

### Database (Drift)
- Schema di `app_database.dart` only; jangan edit `.g.dart` manual.
- Table column: `camelCase` Dart getter → `snake_case` SQL otomatis.
- Unique constraint: `qrPayload` (JSON string) untuk deteksi duplikat.
- Timestamp: `IntColumn` epoch milliseconds (bukan `DateTime` column).

### Repository
- Satu class per aggregate (`GuestRepository`).
- Method async, return domain model (`GuestModel`), bukan Drift row.
- `upsertFromQr`: cek existing by `qrPayload` unique → return existing atau insert baru.

### State Management (Riverpod)
- Provider di `core/providers.dart` only.
- Gunakan `Provider` untuk stateless (db, repo, router), `FutureProvider` untuk list.
- UI: `ref.watch(provider)` di `build`, `ref.read(provider)` di callback.

### Routing (go_router)
- Route di `app_router.dart` only.
- Pass data via `state.extra` (Map), bukan query params.
- `/form` extra: `{'qrPayload': QrPayload}` · `/guest-detail` extra: `{'guest': GuestModel}`.

### QR & Enkripsi
- `QrPayload.fromJson` tolerant: missing optional fields → null, invalid JSON → throw FormatException.
- `QrCrypto.encrypt/decrypt` (AES-256-CBC): format output `<ivBase64>:<cipherBase64>`.
- Deteksi QR terenkripsi vs plain JSON dilakukan sebelum `fromJson`.

### Camera Lifecycle (Scan Screen)
- Gunakan `WidgetsBindingObserver` + `didChangeAppLifecycleState` untuk start/stop camera.
- Camera start di `initState`, stop di `dispose` dan saat `AppLifecycleState.paused`/`detached`.
- Scan screen sekarang full-screen overlay (GoRoute dengan `parentNavigatorKey`), bukan tab.

### Form Validation
- `nama` required min 2 char · `noMeja` numeric only jika diisi · `instansi` free text.
- `kehadiran` radio (Ya/Tidak). Duplicate → snackbar "Tamu sudah terdaftar".

### Auto-Refresh Pattern
- Setelah mutasi data (save, import, delete): invalidate `filteredGuestListProvider`, `filteredGuestCountProvider`, `guestListProvider`.
- `statsProvider` watch `guestListProvider` untuk auto-refresh statistik.
- Home screen pakai `filteredGuestListProvider(filterParams)` (family provider), bukan `guestListProvider` langsung.

### CSV Import/Export
- Export: header `id,nama,instansi,no_meja,scanned_at` + rows, share via `share_plus`.
- Import: header case-insensitive, `id` & `nama` wajib, `kehadiran` parse `true/false/yes/no/ya/tidak/1/0`.
- Template CSV tersedia di ImportScreen.

### PDF QR Export
- `qr_pdf_exporter.dart`: A4, grid 2×3 (6 QR/halaman), tiap kartu: QR + nama + instansi + noMeja.
- Badge Designer: 2 tombol terpisah — "Ekspor PDF Badge" (badge desain) & "Ekspor QR PDF" (kode QR grid).
### Error Handling
- `try/catch` di repository & UI action (`_save`, `_onDetect`, `_pickAndParseCsv`, `_saveAll`).
- UI: `AsyncValue.when(data, loading, error)` di HomeScreen; snackbar untuk user-facing error.
- Jangan swallow exception tanpa log; minimal `debugPrint`.

### Hal yang Dihindari
- ❌ Edit `.g.dart` (generated) manual.
- ❌ Business logic di widget `build()`; pindah ke repository.
- ❌ `setState` untuk data Riverpod; gunakan `ref.watch`.
- ❌ Hardcode string UI.
- ❌ Import `dart:io` di kode shared; wrap di service.
- ❌ Menambah dependency baru tanpa alasan kuat (YAGNI).

---

**Catatan:** Perbarui file ini saat arsitektur atau dependency berubah signifikan.
