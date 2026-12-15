# AGENTS.md — Hadir (Registrasi Tamu, Flutter Android)

## Ringkasan Proyek & Tech Stack

Aplikasi Flutter Android untuk registrasi tamu acara via QR Code (**offline-first**, tanpa server). QR berisi JSON `{id, idUnik?, nama?, instansi?, noMeja?, kehadiran?, customFields?}`, form pre-filled, simpan ke SQLite (Drift), deteksi duplikat via `idUnik` (fallback `qrPayload`). Fitur: enkripsi payload QR (AES-256-CBC), mode Kiosk (scan mandiri tamu), PIN gate, ekspor/impor CSV, PDF QR/badge/statistik, dashboard statistik, backup/restore JSON, multi-select bulk actions, search/filter/sort/paginasi, detail tamu.

**Stack:** Flutter 3.50+, Dart 3.14 (`sdk: ^3.14.0`), `mobile_scanner` (QR), `permission_handler` (kamera), `drift` + `sqlite3_flutter_libs` (DB), `go_router` (navigasi), `flutter_riverpod` + `riverpod_annotation` (DI/state), `intl` (format tanggal/lokalisasi `id_ID`), `csv` + `file_picker` + `share_plus` (CSV import/export), `pdf` + `qr_flutter` (PDF QR/badge), `encrypt` (AES-256-CBC), `flutter_hooks`, `path_provider` + `path` (lokasi DB).

## Arsitektur & Struktur Direktori

```
lib/
├── main.dart                  # Entry: ProviderScope + MaterialApp.router, init locale id_ID
├── core/
│   ├── providers.dart         # Riverpod: db, repo, filter, badge config, stats, PIN, file service;
│   │                          #   extension invalidateGuestLists()
│   ├── constants/             # app_info.dart (versi/nama) · breakpoints.dart (WindowSizeClass)
│   ├── layout/badge_layout.dart        # Geometri elemen badge
│   ├── models/                # badge_config.dart (BadgeConfig) · filter_params.dart (FilterParams, SortField)
│   ├── router/app_router.dart  # GoRouter (lihat bagian Routing)
│   ├── services/file_service.dart      # Wrapper I/O file (termasuk folder alat)
│   └── utils/                         # backup, PDF (QR/badge/stats), CSV, crypto, QR layout, help,
│                                      #   csv_converter (konversi CSV), card_slicer (potong kartu)
├── data/
│   ├── database/app_database.dart      # Drift schema v5: Guests + AppSettings, migrasi 1→5
│   ├── database/app_database.g.dart    # Generated (build_runner) — JANGAN EDIT MANUAL
│   └── repositories/guest_repository.dart  # upsert, filter, bulk, stats, PIN, backup/restore
├── domain/models/             # qr_payload.dart (QrPayload) · guest.dart (GuestModel)
└── presentation/
    ├── screens/               # main_navigation, home, scan, kiosk, form, import, stats,
    │                          #   guest_detail, badge_designer, more, pin_change, help,
    │                          #   tools, csv_convert, pdf_card_extract
    └── widgets/               # komponen per fitur: badge_*, home_*, guest_*, form_*,
                               #   filter_chips, import_*, pin_verification_dialog
test/                          # unit, repository, providers, database_migration, backup_service,
                               #   badge_preset, help_feedback, scan_screen_lifecycle, widget
android/                       # AndroidManifest (CAMERA) · build.gradle.kts (namespace id.hadir.app)
.github/workflows/release.yml  # CI: analyze → test → build APK --split-per-abi → GitHub Release
```

**Pola Data Flow:**
```
QR Scan / Kiosk → (decrypt jika terenkripsi) → QrPayload.fromJson()
→ FormScreen (pre-filled) → validate → GuestRepository.upsertFromQr()
→ cari by idUnik (jika ada) ?? by qrPayload → update (isDuplicate=true) atau insert
→ pop → ref.invalidateGuestLists() (filtered list/count, guestList, stats, statsByInstansi)

CSV Import → parse → list QrPayload → preview → batch upsertFromQr
→ invalidateGuestLists() → PDF export (opsional) → share sheet

Bulk / Swipe Delete → GuestRepository.deleteById / deleteAll → invalidateGuestLists()

Backup → JSON (guests + settings + appVersion) → share
Restore → parse & validasi → transaction: hapus semua → insert ulang → invalidate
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
flutter test --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn  # Unit + widget tests
flutter test --coverage --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn  # Coverage report (lcov.info)
dart format .                            # Format kode
```

## Konvensi & Aturan Penulisan Kode

### Umum
- **Bahasa:** Dart 3, null-safety wajib, `analysis_options.yaml` = `flutter_lints` (strict).
- **Format:** `dart format .` sebelum commit.
- **Naming:** `lowerCamelCase` variabel/fungsi, `UpperCamelCase` class/type, `snake_case` file & package.
- **Imports:** Urut: `dart:*`, `package:flutter/*`, `package:<pub_deps>`, `package:hadir/*`.
- **Widget:** Prefer `const` constructor, `ConsumerWidget`/`ConsumerStatefulWidget` untuk Riverpod.
- **Teks UI:** Bahasa Indonesia (tidak di-hardcode tersebar; gunakan konstanta/util bila berulang).
- **Responsif:** `WindowSizeClass.fromWidth` (`breakpoints.dart`) untuk `NavigationBar` vs `NavigationRail`, list vs grid.

### Database (Drift)
- Schema di `app_database.dart` only; jangan edit `.g.dart` manual.
- Table column: `camelCase` Dart getter → `snake_case` SQL otomatis.
- `Guests`: `id` (autoIncrement), `qrPayload` (UNIQUE), `nama`, `instansi?`, `noMeja?`, `kehadiran?`, `scannedAt`, `createdAt`, `customFields` (JSON string, default `'{}'`), `idUnik?`.
- `AppSettings`: `key` (PK) + `value` — dipakai untuk PIN (`app_pin`) dan setting lain.
- Timestamp: `IntColumn` epoch milliseconds (bukan `DateTime` column).
- `schemaVersion` saat ini **5**. Setiap perubahan schema: naikkan versi + tambah langkah di `MigrationStrategy.onUpgrade` dan tes di `database_migration_test.dart`.

### Repository
- Satu class per aggregate (`GuestRepository`).
- Method async, return domain model (`GuestModel`), bukan Drift row.
- `upsertFromQr`: cari existing by `idUnik` (jika ada), fallback `qrPayload` → update (`isDuplicate: true`) atau insert (`isDuplicate: false`).
- Query berat pakai `selectOnly` + agregat (lihat `countFiltered`, `getStats`), bukan load semua baris.
- Operasi multi-langkah yang harus atomik (restore) dibungkus `_db.transaction`.

### State Management (Riverpod)
- Provider di `core/providers.dart` only.
- `Provider` untuk stateless (db, repo, file service), `FutureProvider`/`FutureProvider.family` untuk data async, `StateProvider` untuk filter & badge config, `StateNotifierProvider` untuk PIN.
- UI: `ref.watch(provider)` di `build`, `ref.read(provider)` di callback.
- `filteredGuestListProvider`/`filteredGuestCountProvider` menerima `FilterParams` sebagai family parameter; `guestListProvider` = delegasi default params.

### Routing (go_router)
- Route di `app_router.dart` only, `rootNavigatorKey` untuk halaman full-screen.
- Shell tab: `/` (Tamu), `/stats`, `/more`.
- Route modal/full-screen: `/form`, `/scan`, `/kiosk`, `/csv-import`, `/guest-detail`, `/badge-designer`, `/pin-change`, `/help`.
- Pass data via `state.extra` (Map), bukan query params.
- `/form` extra: `{'qrPayload': QrPayload|String, 'kioskMode': bool}` · `/guest-detail` extra: `{'guest': GuestModel}`.

### QR & Enkripsi
- `QrPayload.fromJson` tolerant: missing optional fields → null, invalid JSON → throw FormatException.
- `QrCrypto.encrypt/decrypt` (AES-256-CBC): format output `<ivBase64>:<cipherBase64>`.
- Deteksi QR terenkripsi vs plain JSON (regex/prefix) dilakukan sebelum `fromJson`.
- `toQrString()` menghasilkan payload terenkripsi untuk QR.

### Camera Lifecycle (Scan & Kiosk Screen)
- Gunakan `WidgetsBindingObserver` + `didChangeAppLifecycleState` untuk start/stop camera.
- Camera start di `initState`, stop di `dispose` dan saat `AppLifecycleState.paused`/`detached`.
- Scan/kiosk adalah full-screen overlay (GoRoute dengan `parentNavigatorKey`), bukan tab.
- Permission kamera via `permission_handler`; controller dapat di-inject untuk test.

### Form Validation
- `nama` required min 2 char · `noMeja` numeric only jika diisi · `instansi` free text.
- `kehadiran` dropdown (Ya/Tidak). Duplicate → snackbar "Tamu sudah terdaftar".
- Custom fields dinamis mengikuti `customFields` dari QR.

### Auto-Refresh Pattern
- Setelah mutasi data (save, import, delete, bulk, restore): panggil `ref.invalidateGuestLists()` (extension di `providers.dart`).
- Extension meng-invalidate `filteredGuestListProvider`, `filteredGuestCountProvider`, `guestListProvider`, `statsProvider`, `statsByInstansiProvider`.
- Home screen pakai `filteredGuestListProvider(filterParams)` (family), bukan `guestListProvider` langsung.

### CSV & PDF Export
- Export CSV: header `id,nama,instansi,no_meja,scanned_at` + rows, share via `share_plus`; export filtered mengambil semua baris yang cocok filter (bypass paginasi).
- Import CSV: header case-insensitive, `id` & `nama` wajib, `kehadiran` parse `true/false/yes/no/ya/tidak/1/0`; template tersedia di ImportScreen.
- `qr_pdf_exporter.dart`: A4, grid 2×3 (6 QR/halaman), kartu = QR + nama + instansi + noMeja.
- `badge_pdf_exporter.dart`: badge sesuai `BadgeConfig` (ukuran QR, field, logo, warna) · `stats_pdf_exporter.dart`: laporan statistik.
- Badge Designer: tombol terpisah "Ekspor PDF Badge" & "Ekspor QR PDF".

### Menu Alat (tools)
- Rute: `/tools` → `/tools/csv-convert`, `/tools/pdf-extract` (full-screen, `parentNavigatorKey`, bebas PIN).
- `CsvConverter` & `CardSlicer` wajib tetap murni (tanpa `dart:io`, tanpa plugin) supaya bisa diuji di `flutter test`.
- Render PDF hanya di `pdf_card_extract_screen.dart` lewat `pdfrx`; deteksi grid & crop ada di `CardSlicer`.
- Semua tulis-berkas lewat `FileService` (`toolsDir`, `createDir`, `writeAsBytes`); SAF lewat `flutter_file_dialog`.
- Deteksi seating `CsvConverter.detect` mensyaratkan header sparse; `convertSeating` hanya boleh dipanggil setelah `detect` mengembalikan `CsvFormat.seating`.

### Backup / Restore
- Payload JSON berisi `appVersion`, guests (raw rows termasuk id), dan settings.
- Restore: validasi dulu (`parseBackupJson`), lalu `restoreFromBackup` dalam satu transaksi (hapus → insert ulang).
- PIN ikut tersimpan di settings; jangan menambah data sensitif lain tanpa alasan.

### PIN
- Default PIN `123456` (jika `app_pin` belum ada), minimal 6 digit, ganti PIN hanya jika PIN lama benar dan PIN baru ≠ lama.
- Verifikasi via `pin_verification_dialog.dart`; state di `pinProvider` (`PinNotifier`).

### Error Handling
- `try/catch` di repository & UI action (`_save`, `_onDetect`, `_pickAndParseCsv`, `_saveAll`, restore).
- UI: `AsyncValue.when(data, loading, error)` di layar data; snackbar untuk user-facing error.
- Jangan swallow exception tanpa log; minimal `debugPrint`.

### Alur Kerja (Forge Anything)
- **Skill-first:** cek skill yang relevan sebelum bertindak (proses dulu: brainstorming/debugging/TDD, baru implementasi).
- **Spec & plan:** perubahan non-trivial dimulai dari `docs/specs/` lalu `docs/plans/`; task kecil boleh langsung.
- **Tests before fixes:** tulis tes yang gagal dulu, baru perbaiki. Klaim selesai hanya dengan bukti yang bisa dicek (`flutter test`, `flutter analyze`, render PDF, decode QR).
- **Smallest viable path:** kerjakan minimum yang memenuhi tujuan; jangan refactor di luar scope (YAGNI).
- **Durable handoff:** tinggalkan artefak yang bisa dibaca (spec, plan, tes, commit, laporan).
- **Human-directed:** aksi publik, eksternal, finansial, atau ireversibel menunggu persetujuan pengguna.

### Hal yang Dihindari
- ❌ Edit `.g.dart` (generated) manual.
- ❌ Business logic di widget `build()`; pindah ke repository.
- ❌ `setState` untuk data Riverpod; gunakan `ref.watch`.
- ❌ Hardcode string UI berulang.
- ❌ Import `dart:io` di kode shared; wrap di `FileService`.
- ❌ Menambah dependency baru tanpa alasan kuat (YAGNI).
- ❌ Query `select().get()` untuk agregat besar; gunakan agregat SQL.

---

**Catatan:** Perbarui file ini saat arsitektur, schema database, atau dependency berubah signifikan.
