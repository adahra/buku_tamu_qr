# AGENTS.md — Hadir (Registrasi Tamu, Flutter Android)

## Ringkasan Proyek & Tech Stack

Aplikasi Flutter Android untuk registrasi tamu acara via QR Code (**offline-first**, tanpa server). QR berisi JSON `{id, idUnik?, nama?, instansi?, noMeja?, kehadiran?, customFields?}`, form pre-filled, simpan ke SQLite (Drift), deteksi duplikat via `idUnik` (fallback `qrPayload`). Fitur: enkripsi payload QR (AES-256-CBC), mode check-in cepat (scan QR langsung menandai hadir), sinkronisasi P2P antar HP lewat hotspot + QR pairing, mode Kiosk (scan mandiri tamu), PIN gate, ekspor/impor CSV, PDF QR/badge/statistik, dashboard statistik, backup/restore JSON, multi-select bulk actions, search/filter/sort/paginasi, detail tamu.

**Stack:** Flutter 3.50+, Dart 3.14 (`sdk: ^3.14.0`), `mobile_scanner` (QR), `permission_handler` (kamera), `drift` + `sqlite3_flutter_libs` (DB), `go_router` (navigasi), `flutter_riverpod` + `riverpod_annotation` (DI/state), `intl` (format tanggal/lokalisasi `id_ID`), `csv` + `file_picker` + `share_plus` (CSV import/export), `pdf` + `qr_flutter` (PDF QR/badge), `encrypt` (AES-256-CBC), `flutter_hooks`, `path_provider` + `path` (lokasi DB), `pdfrx` + `flutter_file_dialog` (PDF card extract), `esc_pos_utils_plus` + `print_bluetooth_thermal` (cetak thermal), `image` + `qr` (gambar/QR), `material_ui` + `cupertino_ui` (komponen UI).

## Arsitektur & Struktur Direktori

```
lib/
├── main.dart                  # Entry: ProviderScope + MaterialApp.router, init locale id_ID
├── core/
│   ├── providers.dart         # Riverpod: db, repo, filter, badge config, stats, PIN, file service,
│   │                          #   syncServiceProvider; extension invalidateGuestLists()
│   ├── constants/             # app_info.dart (versi/nama) · app_strings.dart (string UI) ·
│   │                          #   breakpoints.dart (WindowSizeClass)
│   ├── layout/badge_layout.dart        # Geometri elemen badge
│   ├── models/                # badge_config.dart (BadgeConfig) · filter_params.dart (FilterParams, SortField)
│   ├── router/app_router.dart  # GoRouter (lihat bagian Routing)
│   ├── services/file_service.dart      # Wrapper I/O file (termasuk folder alat)
│   ├── services/sync_service.dart      # Transport sinkron P2P: HttpServer host, HttpClient join (dart:io)
│   ├── printing/                     # Bluetooth thermal printer module
│   │   ├── bluetooth_printer_transport.dart
│   │   ├── print_service.dart
│   │   ├── escpos_text.dart
│   │   ├── fake_printer_transport.dart
│   │   ├── badge_thermal_renderer.dart
│   │   └── printer_transport.dart
│   └── utils/                         # backup, PDF (QR/badge/stats), CSV, crypto, QR layout, help,
│                                      #   csv_converter (konversi CSV), card_slicer (potong kartu),
│                                      #   sync_protocol.dart (payload & QR pairing MURNI)
├── data/
│   ├── database/app_database.dart      # Drift schema v6: Guests (+checkinAt) + AppSettings, migrasi 1→6
│   ├── database/app_database.g.dart    # Generated (build_runner) — JANGAN EDIT MANUAL
│   └── repositories/guest_repository.dart  # upsert, check-in cepat, merge sinkron, filter, bulk,
│                                           #   stats, PIN, backup/restore
├── domain/models/             # qr_payload.dart (QrPayload) · guest.dart (GuestModel)
└── presentation/
    ├── screens/               # main_navigation, home, scan, kiosk, checkin, sync, form, import,
    │                          #   stats, guest_detail, badge_designer, more, pin_change, help,
    │                          #   tools, csv_convert, pdf_card_extract
    └── widgets/               # komponen per fitur: badge_*, home_*, guest_*, form_*,
                               #   filter_chips, import_*, checkin_result_card, pin_verification_dialog
test/                          # unit, repository, providers, database_migration, backup_service,
                               #   badge_preset, help_feedback, scan_screen_lifecycle, checkin_screen,
                               #   sync_screen, checkin_sync_repository, sync_protocol, sync_service, widget
android/                       # AndroidManifest (CAMERA, INTERNET) · build.gradle.kts (namespace id.hadir.app)
.github/workflows/release.yml  # CI: analyze → test → build APK --split-per-abi → GitHub Release
```

**Pola Data Flow:**
```
QR Scan / Kiosk → (decrypt jika terenkripsi) → QrPayload.fromJson()
→ FormScreen (pre-filled) → validate → GuestRepository.upsertFromQr()
→ cari by idUnik (jika ada) ?? by qrPayload → update (isDuplicate=true) atau insert
→ pop → ref.invalidateGuestLists() (filtered list/count, guestList, stats, statsByInstansi)

Check-in Cepat → scan QR → QrPayload.fromJson() (dekripsi otomatis)
→ GuestRepository.checkInByPayload() → CheckInSuccess / CheckInAlready / CheckInNotFound
→ CheckinResultCard + haptic/sound → invalidateGuestLists() → auto-lanjut / daftarkan tamu

Sinkronisasi P2P (host) → startHost() → POST /sync (token) → decodeSyncPayload()
→ GuestRepository.mergeGuests() → balas snapshot terbaru → event MergeResult → invalidateGuestLists()
Sinkronisasi P2P (join) → scan QR pairing → decodePairingQr() → POST snapshot lokal ke kandidat IP
→ terima snapshot host → decodeSyncPayload() → mergeGuests() → invalidateGuestLists()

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
- `Guests`: `id` (autoIncrement), `qrPayload` (UNIQUE), `nama`, `instansi?`, `noMeja?`, `kehadiran?`, `scannedAt`, `createdAt`, `customFields` (JSON string, default `'{}'`), `idUnik?`, `checkinAt?`.
- `AppSettings`: `key` (PK) + `value` — dipakai untuk PIN (`app_pin`) dan setting lain.
- Timestamp: `IntColumn` epoch milliseconds (bukan `DateTime` column). `checkinAt?` = waktu hadir (epoch ms); `scannedAt` tetap waktu registrasi dan tidak diubah saat check-in.
- `schemaVersion` saat ini **6** (migrasi `5 → 6` hanya `addColumn(guests, guests.checkinAt)`; data lama `checkinAt` null). Setiap perubahan schema: naikkan versi + tambah langkah di `MigrationStrategy.onUpgrade` dan tes di `database_migration_test.dart`.

### Repository
- Satu class per aggregate (`GuestRepository`).
- Method async, return domain model (`GuestModel`), bukan Drift row.
- `upsertFromQr`: cari existing by `idUnik` (jika ada), fallback `qrPayload` → update (`isDuplicate: true`) atau insert (`isDuplicate: false`). Bila tamu disimpan dengan `kehadiran = true` dan `checkinAt` masih null, isi `checkinAt = now`; jangan pernah menimpa `checkinAt` yang sudah ada.
- `checkInByPayload(QrPayload)`: cari by `idUnik` lalu fallback `qrPayload`. Tidak ketemu → `CheckInNotFound` (tanpa insert); sudah hadir → `CheckInAlready` (tanpa menulis DB/menimpa `checkinAt`); belum hadir → update `kehadiran = true` + `checkinAt = now` (tanpa mengubah `scannedAt`) → `CheckInSuccess`.
- `mergeGuests(List<GuestModel>)`: **logika merge ada di repository ini (bukan di `sync_protocol.dart`)**, dalam satu transaksi DB. Cocokkan tiap tamu masuk via `idUnik` non-kosong (fallback `qrPayload`). Tidak ketemu → insert baru dengan `scannedAt`/`createdAt`/`checkinAt` dari sumber. Ketemu → isi field kosong (`nama`, `instansi`, `noMeja`, `customFields` `{}` dianggap kosong; string kosong/blank dianggap kosong); `kehadiran` true menang; `checkinAt` paling awal dipertahankan; `idUnik` diisi bila lokal null; `scannedAt`/`createdAt`/`qrPayload` lokal dipertahankan. Tidak menambah/menghapus baris; idempoten (`added=0, updated=0` pada run kedua); mengembalikan `MergeResult(added, updated, unchanged)`.
- Statistik berbasis waktu (`getStats` hari ini/minggu ini, `getPeakHour`, `getHourlyScanCounts`) memakai `COALESCE(checkinAt, scannedAt)` sehingga data lama tanpa `checkinAt` jatuh ke `scannedAt`.
- Query berat pakai `selectOnly` + agregat (lihat `countFiltered`, `getStats`), bukan load semua baris.
- Operasi multi-langkah yang harus atomik (restore, merge) dibungkus `_db.transaction`.

### State Management (Riverpod)
- Provider di `core/providers.dart` only.
- `Provider` untuk stateless (db, repo, file service, `syncServiceProvider`), `FutureProvider`/`FutureProvider.family` untuk data async, `StateProvider` untuk filter & badge config, `StateNotifierProvider` untuk PIN.
- UI: `ref.watch(provider)` di `build`, `ref.read(provider)` di callback.
- `filteredGuestListProvider`/`filteredGuestCountProvider` menerima `FilterParams` sebagai family parameter; `guestListProvider` = delegasi default params.

### Routing (go_router)
- Route di `app_router.dart` only, `rootNavigatorKey` untuk halaman full-screen.
- Shell tab: `/` (Tamu), `/stats`, `/more`.
- Route modal/full-screen: `/form`, `/scan`, `/kiosk`, `/checkin`, `/sync`, `/csv-import`, `/guest-detail`, `/badge-designer`, `/printer`, `/pin-change`, `/help`.
- `/checkin` (FAB **Check-in** di Beranda) dan `/sync` (tile **Sinkronisasi Data** di Lainnya) memakai `parentNavigatorKey: rootNavigatorKey`.
- Pass data via `state.extra` (Map), bukan query params.
- `/form` extra: `{'qrPayload': QrPayload|String, 'kioskMode': bool}` · `/guest-detail` extra: `{'guest': GuestModel}`.

### QR & Enkripsi
- `QrPayload.fromJson` tolerant: missing optional fields → null, invalid JSON → throw FormatException.
- `QrCrypto.encrypt/decrypt` (AES-256-CBC): format output `<ivBase64>:<cipherBase64>`.
- Deteksi QR terenkripsi vs plain JSON (regex/prefix) dilakukan sebelum `fromJson`.
- `toQrString()` menghasilkan payload terenkripsi untuk QR.

### Camera Lifecycle (Scan, Kiosk, Check-in & Sync Join)
- Gunakan `WidgetsBindingObserver` + `didChangeAppLifecycleState` untuk start/stop camera.
- Camera start di `initState`, stop di `dispose` dan saat `AppLifecycleState.paused`/`detached`.
- Scan/kiosk/checkin/sync adalah full-screen overlay (GoRoute dengan `parentNavigatorKey`), bukan tab.
- Permission kamera via `permission_handler`; controller dapat di-inject untuk test.
- Check-in cepat & mode Gabung sinkron memakai guard `_startCameraSafely`: jangan start saat app paused, saat kartu hasil/proses berjalan, atau saat controller sudah `isStarting`/`isRunning` (mencegah double-start). Timer auto-lanjut check-in dibatalkan saat app paused. Mode host sinkron tidak memakai kamera; server dihentikan saat kembali ke pilihan layar atau `dispose`.

### Form Validation
- `nama` required min 2 char · `noMeja` numeric only jika diisi · `instansi` free text.
- `kehadiran` dropdown (Ya/Tidak). Duplicate → snackbar "Tamu sudah terdaftar".
- Custom fields dinamis mengikuti `customFields` dari QR.

### Auto-Refresh Pattern
- Setelah mutasi data (save, import, delete, bulk, restore, check-in, merge sinkron): panggil `ref.invalidateGuestLists()` (extension di `providers.dart`).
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

### Check-in Cepat & Sinkronisasi P2P
- Rute `/checkin`: kamera langsung scan QR → `checkInByPayload` (QR terenkripsi didekripsi otomatis lewat `QrPayload.fromJson`). Kartu hasil besar: hijau `CheckInSuccess` (nama, instansi, meja, "Hadir • HH:mm"), kuning `CheckInAlready` ("Sudah check-in • HH:mm", atau tanpa jam bila `checkinAt` null pada data lama), merah `CheckInNotFound` (tombol **Daftarkan Tamu** → `/form` dan **Lanjut Scan**). Kartu hijau/kuning auto-lanjut 2 dtk; selama kartu tampil kamera berhenti & scan diabaikan. Umpan balik `HapticFeedback` + `SystemSound`. Counter app bar "Hadir X / Y" dari `statsProvider`.
- `sync_protocol.dart` wajib **murni**: hanya `dart:convert` + model (`GuestModel`), tanpa `dart:io`/plugin, agar bisa diuji di `flutter test`. Isinya encode/decode payload sinkron `{format:'hadir_sync', v:1, guests:[...]}` dan QR pairing `{type:'hadir_sync', v:1, ips:[...], port, token}` + validasi ketat (`FormatException`). Aturan merge TIDAK di sini — ada di `GuestRepository.mergeGuests`.
- `sync_service.dart` = transport (`dart:io`): `startHost()` bind `HttpServer` di `0.0.0.0:0`, kumpulkan IPv4 non-loopback (prioritas `192.168.*`, `10.*`, `172.16–31.*`), token acak 128-bit per sesi, hanya `POST /sync` (path/method lain 404, token salah 401, body >10 MB 413, payload invalid 400). Body request/response dienkripsi AES-256-CBC dengan kunci 32-byte turunan token sesi (`encryptSyncPayload`/`decryptSyncPayload` di `sync_protocol.dart`, format `hadir_sync_enc:v1:<iv>:<cipher>`); plaintext ditolak 400. `joinWithQr(raw)` parse QR, kirim snapshot lokal ke tiap IP kandidat (timeout koneksi 2 dtk per IP, timeout respons 15 dtk), merge snapshot host. `stop()` menutup server/stream/client.
- Waktu sinkron terakhir disimpan di AppSettings `last_sync_at` (epoch ms, konstanta `kLastSyncSettingKey`) setiap kali merge host sukses atau join sukses. Layar `/checkin` menampilkan chip "Sinkron terakhir: HH:mm" (atau "Belum pernah sinkron"); bila > 15 menit diberi penanda "· waktunya sinkron". Layar Tuan Rumah menampilkan pengingat "Sinkronkan tiap ±15 menit…".
- Alur 3–4 HP: satu HP jadi **Tuan Rumah** (nyalakan hotspot, buka `/sync` → Tuan Rumah → Mulai, tampilkan QR pairing), HP lain bergabung ke hotspot tersebut lalu buka `/sync` → Gabung → scan QR host. Host melayani join berulang selama layar host terbuka; tiap join menukar snapshot penuh dua arah (host merge kiriman lalu balas snapshot terbaru). HP yang join lebih awal tidak otomatis menerima data yang masuk belakangan, jadi lakukan **satu putaran join akhir** dari semua HP agar rekap konsisten.
- Sinkronisasi **tidak** mengirim penghapusan, `AppSettings`, PIN, atau badge config. Kunci dedup: `idUnik` (jika tidak kosong) fallback `qrPayload`.

### Backup / Restore
- Payload JSON berisi `appVersion`, guests (raw rows termasuk id, `idUnik`, `checkinAt`), dan settings.
- Restore: validasi dulu (`parseBackupJson`), lalu `restoreFromBackup` dalam satu transaksi (hapus → insert ulang). Backup lama tanpa `idUnik`/`checkinAt` tetap bisa diparse (null).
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
- ❌ Import `dart:io` di kode shared; wrap di `FileService`. ❌ `dart:io`/plugin di `sync_protocol.dart` (harus murni).
- ❌ Menambah dependency baru tanpa alasan kuat (YAGNI).
- ❌ Query `select().get()` untuk agregat besar; gunakan agregat SQL.

---

**Catatan:** Perbarui file ini saat arsitektur, schema database, atau dependency berubah signifikan.
