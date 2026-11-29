# AGENTS.md — Registrasi Tamu (Flutter Android)

## Ringkasan Proyek & Tech Stack

Aplikasi Flutter Android untuk registrasi tamu via QR Code (offline-first). QR berisi JSON `{id, nama?, instansi?, noMeja?, kehadiran?}`, form pre-filled, simpan ke SQLite (Drift), deteksi duplikat via unique constraint. Fitur tambahan: ekspor/impor CSV, generate PDF QR code, detail tamu.

**Stack:** Flutter 3.13+, Dart 3, `mobile_scanner` (QR), `drift` + `sqlite3_flutter_libs` (DB), `go_router` (navigasi), `flutter_riverpod` (DI/state), `intl` (format tanggal), `csv` + `file_picker` + `share_plus` (CSV import/export), `pdf` + `qr_flutter` (PDF QR export), `flutter_hooks`.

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
│       └── qr_pdf_exporter.dart   # Generate PDF A4 dengan QR codes (grid 2×3, 6/halaman)
├── data/
│   ├── database/
│   │   ├── app_database.dart      # Drift schema: Guests(id, qrPayload UNIQUE, nama, instansi, noMeja, scannedAt, createdAt)
│   │   └── app_database.g.dart    # Generated Drift code (build_runner)
│   └── repositories/
│       └── guest_repository.dart  # upsertFromQr(QrPayload), getAll(limit,offset), count()
├── domain/models/
│   ├── qr_payload.dart            # QrPayload: id, nama?, instansi?, noMeja?, kehadiran? + fromJson/toJson/copyWith/isValid
│   └── guest.dart                 # GuestModel: wraps Drift row, DateTime conversion (epoch ms)
└── presentation/
    ├── screens/
    │   ├── home_screen.dart       # ConsumerWidget: AsyncValue<List<GuestModel>>, ListView + FAB→/scan, AppBar: export/import CSV
    │   ├── scan_screen.dart       # ConsumerStatefulWidget: MobileScannerController, onDetect→parse JSON→push /form
    │   ├── form_screen.dart       # ConsumerStatefulWidget: FormState, TextEditingControllers, validasi, simpan, kehadiran radio
    │   ├── import_screen.dart     # ConsumerStatefulWidget: CSV pick, parse, QR preview dialog, batch save, PDF export
    │   └── guest_detail_screen.dart # StatelessWidget: detail tamu + QR payload
    └── widgets/
        └── guest_tile.dart        # StatelessWidget: Card/ListTile dengan nama, instansi, noMeja, waktu scan

test/
├── unit_test.dart                 # QrPayload, GuestModel, exportGuestsToCsv tests
└── widget_test.dart               # HomeScreen build test

android/
├── app/src/main/AndroidManifest.xml  # CAMERA permission + hardware features
└── app/build.gradle.kts           # namespace io.github.adahra.registrasi_tamu, minSdk=flutter.default
```

**Pola Data Flow:**
```
QR Scan (ScanScreen) → QrPayload.fromJson() → context.push('/form', extra: {'qrPayload': payload})
→ FormScreen (pre-filled) → validate → GuestRepository.upsertFromQr() → Drift insert (onConflict: return existing)
→ pop to HomeScreen → guestListProvider.refresh() → ListView update

CSV Import (ImportScreen) → parse CSV → list QrPayload → preview QR dialog → batch save via upsertFromQr
→ PDF export (optional) → share sheet
```

## Perintah Build, Run, & Test

```bash
# Dependencies & codegen
flutter pub get
flutter pub run build_runner build --delete-conflicting-outputs

# Development
flutter run                    # Debug di device/emulator
flutter run --release          # Profile/release mode

# Build
flutter build apk --debug      # APK debug
flutter build apk --release    # APK release (butuh signing config di build.gradle.kts)

# Quality
flutter analyze                # Static analysis (lints)
flutter test                   # Unit + widget tests
flutter test --coverage        # Coverage report (lcov.info)
```

## Konvensi & Aturan Penulisan Kode

### Umum
- **Bahasa:** Dart 3, null-safety wajib, `analysis_options.yaml` = `flutter_lints` (strict).
- **Format:** `dart format .` sebelum commit.
- **Naming:** `lowerCamelCase` variabel/fungsi, `UpperCamelCase` class/type, `snake_case` file & package.
- **Imports:** Urut: `dart:*`, `package:flutter/*`, `package:<pub_deps>`, `package:registrasi_tamu/*` (relatif).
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
- UI watch via `ref.watch(provider)` di `build`, `ref.read(provider)` di callback.

### Routing (go_router)
- Route di `app_router.dart` only.
- Pass data via `state.extra` (Map), bukan query params.
- `context.push('/form', extra: {'qrPayload': payload})` → `FormScreen(qrPayload: extra['qrPayload'])`.
- `/guest-detail` extra: `{'guest': GuestModel}`.

### QR & Form
- `QrPayload.fromJson` tolerant: missing optional fields → null, invalid JSON → throw FormatException.
- Form validation: `nama` required min 2 char, `noMeja` numeric only (jika diisi), `instansi` free text, `kehadiran` radio (Ya/Tidak).
- Duplicate handling: `GuestRepository` return existing → UI show snackbar "Tamu sudah terdaftar".

### CSV Import/Export
- Export: `csv_exporter.dart` → header `id,nama,instansi,no_meja,scanned_at` + rows, share via `share_plus`.
- Import: `file_picker` pick CSV → parse header case-insensitive → `id` & `nama` wajib, `kehadiran` parse `true/false/yes/no/ya/tidak/1/0`.
- Template CSV download di ImportScreen.

### PDF QR Export
- `qr_pdf_exporter.dart`: A4, grid 2×3 (6 QR/halaman), each card: QR code + nama + instansi + noMeja.
- Uses `pdf` + `qr_flutter` (via `pw.BarcodeWidget`).

### Error Handling
- `try/catch` di repository & UI action (`_save`, `_onDetect`, `_pickAndParseCsv`, `_saveAll`).
- UI: `AsyncValue.when(data, loading, error)` di HomeScreen; snackbar untuk user-facing error.
- Jangan swallow exception tanpa log; minimal `debugPrint` atau `ScaffoldMessenger`.

### Testing
- Unit: domain models (`QrPayload`, `GuestModel`), utils (`exportGuestsToCsv`) di `test/unit_test.dart`.
- Widget: screen build + basic interaction di `test/widget_test.dart`.
- Mock: gunakan `ProviderScope` override untuk repo/db di widget test (belum diimplementasikan).

### Hal yang Dihindari
- ❌ Edit file `.g.dart` (generated) manual.
- ❌ Business logic di widget `build()`; pindah ke repository/notifier.
- ❌ `setState` di `ConsumerStatefulWidget` untuk data dari Riverpod; gunakan `ref.watch`.
- ❌ Hardcode string UI; gunakan `const` atau `AppLocalizations` (jika i18n nanti).
- ❌ Import `dart:io` di kode shared (platform-specific); wrap di service/platform channel.
- ❌ Menambah dependency baru tanpa alasan kuat (YAGNI).

---

**Catatan:** File ini dibuat otomatis berdasarkan inspeksi kode. Perbarui saat arsitektur/dependency berubah signifikan.