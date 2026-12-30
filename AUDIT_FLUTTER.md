# AUDIT_FLUTTER — Hasil Audit `buku_tamu_qr` (hadir)

**Tanggal audit:** 2026-12-29  
**Proyek:** `buku_tamu_qr` (paket `hadir`)  
**Lokasi:** `/home/tovi/Projects/buku_tamu_qr`  
**Scope:** Fase 1–5 sesuai `audit-flutter-lengkap`. Read-only — tidak ada file yang dimodifikasi.

---

## Fase 0 — Ringkasan Eksekutif

| Aspek | Hasil |
|-------|-------|
| `flutter analyze` | 0 issues |
| `flutter test` (335 tes) | 335/335 passed |
| `dart format` | 15 file perlu diformat (belum diformat) |
| `dart pub outdated` | 15 dependensi lebih baru tersedia, 1 terbatas (`qr` ^3.0.3 → resolvable 4.0.1) |
| Kode ditaftir | Read-only, tidak ada modifikasi |

**Veredikt umum:** Kodebase bersih, terstruktur dengan baik, dan mengikuti konvensi AGENTS.md secara ketat. Tidak ada temuan kritis yang membahayakan integritas data atau keamanan. Temuan utama adalah keterlambatan dependensi dan beberapa peluang optimasi performa UI.

---

## Fase 1 — Kesehatan Dependensi & Analisis Statis

### 1.1 `flutter analyze`

`flutter analyze --no-fatal-infos` → **No issues found!** (0 issues, 2.3s).

### 1.2 `dart pub outdated`

Dependensi langsung yang lebih baru tersedia:

| Paket | Saat Ini | Resolvable | Terbaru |
|-------|----------|------------|---------|
| csv | 8.1.0 | 9.0.0 | 9.0.0 |
| image | 4.14.0 | 4.15.1 | 4.15.1 |
| pdfrx | 3.8.2 | 3.9.1 | 3.9.1 |
| qr | 3.0.3 | 3.0.3 | 4.0.1 |

Dependensi transitif yang lebih baru tersedia: archive, bidi, cross_file, jni_util, material_color_utilities, pdfrx_engine, petitparser, pointycastle, sqlite3, test_api, xml, cli_util (8 terlock di pubspec.lock).

**Masalah teridentifikasi:** `qr` dibatasi ke `^3.0.3` sedangkan versi resolvable adalah 4.0.1. Perlu edit `pubspec.yaml` atau `dart pub upgrade --major-versions` untuk naikkan.

### 1.3 `analysis_options.yaml`

- Mengextends `package:flutter_lints/flutter.yaml` (strict).
- Override: `dead_code`, `unnecessary_non_null_assertion`, `unnecessary_null_comparison`, `unnecessary_const`, `unnecessary_new` sebagai `error`.
- Linter rules aktif: `avoid_print`, `avoid_unnecessary_containers`, `avoid_web_libraries_in_flutter`, `no_logic_in_create_state`, `prefer_const_constructors`, `prefer_const_constructors_in_immutables`, `prefer_const_declarations`, `prefer_const_literals_to_create_immutables`, `sized_box_for_whitespace`, `sort_child_properties_last`, `use_build_context_synchronously`.
- Exclude: `build/**`, `android/**`.

### 1.4 `dart format`

`dart format --output none --set-exit-if-changed .` → **15 file perlu diformat** (keluaran exit code 1). Diformat ulang 130 file, 15 berubah. File yang perlu format:

- `lib/core/layout/badge_layout.dart`
- `lib/core/models/badge_config.dart`
- `lib/core/providers.dart`
- `lib/core/utils/badge_pdf_exporter.dart`
- `lib/data/repositories/guest_repository.dart`
- `lib/domain/models/custom_field_config.dart`
- `lib/presentation/screens/admin_custom_fields_screen.dart`
- `lib/presentation/screens/form_screen.dart`
- `lib/presentation/screens/home_screen.dart`
- `lib/presentation/widgets/badge_preview.dart`
- `lib/presentation/widgets/badge_settings_column.dart`
- `test/badge_background_test.dart`
- `test/badge_preset_test.dart`
- `test/custom_field_config_test.dart`
- `test/widgets/badge_settings_column_test.dart`

---

## Fase 2 — Arsitektur, Routing, & Lapisan Data

### 2.1 Struktur Direktori

Pemisahan lajur yang bersih sesuai AGENTS.md:

```
lib/
  main.dart
  core/          providers, router, services, utils, models, constants, layout, printing
  data/          database (Drift), repositories
  domain/models/ qr_payload, guest, custom_field_config
  presentation/  screens, widgets
```

Tiap lajur bertanggung jawab satu tanggung jawab. Tidak ada logika bisnis di widget `build()`.

### 2.2 State Management (Riverpod)

Semua provider didefinisikan di `lib/core/providers.dart` saja:
- `Provider` untuk stateless (db, repo, file service, syncService).
- `FutureProvider.family` untuk data async dengan parameter `FilterParams`.
- `StateProvider` untuk filter & badge config.
- `StateNotifierProvider` untuk PIN dan custom field config.
- Extension `GuestProviders` untuk `invalidateGuestLists()` setelah mutasi.

UI menggunakan `ref.watch` di `build` dan `ref.read` di callback. Konsisten.

### 2.3 Routing (GoRouter)

Semua route di `lib/core/router/app_router.dart` saja. `rootNavigatorKey` untuk halaman full-screen. Shell tab: `/` (Tamu), `/stats`, `/more`. Route modal/full-screen: `/form`, `/scan`, `/kiosk`, `/checkin`, `/sync`, `/csv-import`, `/guest-detail`, `/badge-designer`, `/printer`, `/pin-change`, `/help`, `/tools`. Data lewat `state.extra` (Map), bukan query params.

### 2.4 Database (Drift)

- Schema di `app_database.dart` saja; `app_database.g.dart` generated, tidak diubah manual.
- `schemaVersion` = 6, migrasi 1→6 terdefinisi dengan `addColumn` bertahap.
- Timestamp sebagai `IntColumn` epoch ms.
- `Guests.qrPayload` UNIQUE. `idUnik?` nullable untuk dedup fallback.
- Operasi multi-langkah (restore, merge) dalam `_db.transaction`.

### 2.5 Kode Murni (Testable)

- `sync_protocol.dart`: hanya `dart:convert` + model, tanpa `dart:io`/plugin. ✓
- `csv_converter.dart` & `card_slicer.dart`: murni, tanpa `dart:io`. ✓
- `csv_importer.dart`: murni. ✓
- `badge_thermal_renderer.dart`: murni (tanpa `dart:io`, waktu dioper pemanggil). ✓

### 2.6 QR & Enkripsi

- `QrPayload.fromJson` tolerant: field opsional hilang → null, JSON invalid → `FormatException`.
- `QrCrypto.encrypt/decrypt` AES-256-CBC, format `<ivBase64>:<cipherBase64>`.
- Kunci dari `const String.fromEnvironment('QR_ENCRYPTION_KEY')` — **tidak ada kunci hardcoded**. ✓
- Deteksi QR terenkripsi vs plain JSON sebelum `fromJson`.

### 2.7 Temuan Fase 2

| # | Temuan | Severitas | Lokasi |
|---|--------|-----------|--------|
| A1 | Tidak ada edit manual pada `*.g.dart`. | — | — |
| A2 | `sync_protocol.dart`, `csv_converter.dart`, `card_slicer.dart`, `csv_importer.dart`, `badge_thermal_renderer.dart` murni. | — | — |
| A3 | Tidak ada kunci enkripsi hardcoded (env var). | — | `lib/core/utils/qr_crypto.dart` |
| A4 | Semua provider di satu file (`providers.dart`). | — | — |
| A5 | Migrasi schema bertahap teruji di `database_migration_test.dart`. | — | — |

---

## Fase 3 — Kualitas Kode, Lifecycle, & Stabilitas Runtime

### 3.1 Kamera & Lifecycle

Semua layar kamera (`scan_screen`, `checkin_screen`, `kiosk_screen`, `sync_screen`) menggunakan:
- `WidgetsBindingObserver` + `didChangeAppLifecycleState`.
- Controller start di `initState`, stop di `dispose` dan saat `AppLifecycleState.paused`/`detached`.
- Guard `_startCameraSafely`: tidak start saat app paused, kartu hasil/proses berjalan, atau controller sudah `isStarting`/`isRunning`.
- Timer auto-lanjut dibatalkan saat app paused.

### 3.2 `mounted` Checks

Sebagian besar `setState` setelah `await` dilindungi oleh `if (mounted)` atau `if (!mounted) return`, tetapi reviewer menemukan 4 titik tanpa guard (D2–D5 di bawah). Perlu ditambahi guard agar tidak `setState` setelah dispose.

### 3.3 `dispose()`

Semua `State`/`ConsumerState` yang memiliki controller (`TextEditingController`, `MobileScannerController`, `ScrollController`, `PdfDocument`) memiliki `override void dispose()` yang memanggil `controller.dispose()`. Tidak ada kebocoran controller yang terdeteksi.

### 3.4 `setState` & Riverpod

Tidak ada `setState` untuk data Riverpod — semua menggunakan `ref.watch`/`ref.read`. Konsisten dengan konvensi AGENTS.md.

### 3.5 Async / Error Handling

- Tidak ada `async void` — semua async method mengembalikan `Future<void>`.
- Tidak ada `print()` — hanya `debugPrint` untuk log development.
- Tidak ada `!!` null assertion.
- Repository dan UI action menggunakan `try/catch`; error user-facing via snackbar; exception tidak di-swallow tanpa log (minimal `debugPrint`).
- `unawaited` digunakan untuk operasi non-blokir (haptic, sound, camera resume, session stop).

### 3.6 `!.` Null Assertions

Beberapa penggunaan `!.` ditemukan setelah pemeriksaan null (contoh: `guest.instansi!.isNotEmpty` setelah `guest.instansi != null`). Ini aman secara runtime tetapi menimbulkan risiko jika null check diabaikan di masa depan. Dianalisis sebagai penilaian rendah.

### 3.7 Temuan Fase 3

| # | Temukan | Severitas | Lokasi | Rekomendasi |
|---|---------|-----------|--------|-------------|
| B1 | Semua layar kamera memiliki `mounted` check + `dispose` yang benar. | — | — | — |
| B2 | Tidak ada `async void`, `print()`, atau `!!`. | — | — | — |
| B3 | Penggunaan `!.` setelah null check di beberapa file. | Rendah | `lib/data/repositories/guest_repository.dart`, `lib/domain/models/guest.dart`, `lib/core/utils/badge_pdf_exporter.dart`, `lib/presentation/screens/form_screen.dart`, `lib/presentation/screens/guest_detail_screen.dart`, `lib/presentation/screens/pdf_card_extract_screen.dart` | Pertimbangkan mengganti dengan null-aware operator atau early return agar lebih defensif. |
| B4 | 15 file perlu `dart format`. | Rendah | 15 file (lihat Fase 1.4) | Jalankan `dart format .` sebelum commit. |
| D1 | Swipe hapus: invalidasi manual 3× `ref.invalidate` (filteredGuestList, filteredGuestCount, guestList) alih-alih `ref.invalidateGuestLists()`; `statsProvider`/`statsByInstansiProvider` tidak difresh; path `catch` tidak invalidate → ghost delete (item hilang UI tapi tetap DB, kembali saat rebuild). `isDeleting` set dimutasi tanpa `setState` → indikator tidak muncul/pulih. | Sedang | `lib/presentation/widgets/guest_list_view.dart:110-125` | Ganti 3 invalidate dengan `if (context.mounted) ref.invalidateGuestLists();` di try dan catch; panggil `setState` untuk `isDeleting.remove`. |
| D2 | `_pickLogo`: `setState` pasca `await file.readAsBytes()` tanpa guard `mounted` (`_pickBackground` di bawahnya sudah guard). Risiko `setState` setelah dispose. | Sedang | `lib/presentation/screens/badge_designer_screen.dart:100-126` | Sisipkan `if (!mounted) return;` sebelum `setState` pasca `readAsBytes`. |
| D3 | `_exitSelection()` (setState) pasca `await repo.bulkUpdate` / `bulkDelete` tanpa guard `mounted` (`_bulkMarkHadir`, `_bulkDelete`). | Sedang | `lib/presentation/screens/home_screen.dart:395-400, 498-503` | `if (!mounted) return;` sebelum `_exitSelection()`, atau guard di awal method. |
| D4 | 3× `setState` pasca `await` tanpa guard `mounted` (`files.isEmpty`, `_parseCsv` pasca `readAsBytes`, `catch`). | Sedang | `lib/presentation/screens/import_screen.dart:50-98` | `if (!mounted) return;` sebelum setiap `setState`. |
| D5 | `setState(() => _isLoading = false)` pasca loop `await repo.upsertFromQr` tanpa guard `mounted`. | Sedang | `lib/presentation/screens/import_screen.dart:138-142` | Guard `mounted` sebelum `setState`. |
| D6 | Rebuild layar home setiap kunci pencarian (tanpa debounce), `setState(() {})` setiap perubahan teks. Sama dengan C9 (Fase 4). | Rendah | `lib/presentation/screens/home_screen.dart:56-58` | Hapus `setState` (baca `controller.text` langsung) atau tambahkan debounce. |
| D7 | Field mati `_isExporting = false`, tidak pernah diubah; `BadgeExportActions` sendiri mengelola `showProgress`/`hideProgress`. | Rendah | `lib/presentation/screens/badge_designer_screen.dart:32`, `:229` | Hapus field dan parameter `isExporting`. |

---

## Fase 4 — Performa UI, Layout, & Keamanan Rilis

### 4.1 ListView / GridView

| File | Baris | Widget | Catatan |
|------|-------|--------|---------|
| `guest_grid_view.dart` | 36 | `GridView.builder` | ✓ Optimal untuk daftar besar (tamu) |
| `guest_list_view.dart` | 38 | `ListView.separated` | ✓ Optimal untuk daftar besar (tamu) |
| `stats_screen.dart` | 702 | `ListView.separated` | ✓ Optimal |
| `import_parsed_list.dart` | 27 | `ListView.separated` | ✓ Optimal |
| `all_qr_dialog.dart` | 29 | `ListView.separated` | ✓ Aman (dialog 420 px, terbatas) |
| `admin_custom_fields_screen.dart` | 116 | `ReorderableListView.builder` | ✓ Optimal |
| `csv_convert_screen.dart` | 287 | `ListView(` | ~14 widget statis; rendah |
| `more_screen.dart` | 33 | `ListView(` | ~15 `ListTile` menu statis; rendah |
| `guest_detail_screen.dart` | 104 | `ListView(` | Baris detail satu entitas (~10); rendah |
| `pdf_card_extract_screen.dart` | 325 | `ListView(` | Kontrol formulir ekstrak PDF; rendah |
| `sync_screen.dart` | 363, 389 | `ListView(` | Kartu mode + UI host statis; rendah |
| `tools_screen.dart` | 19 | `ListView(` | Kartu alat statis; rendah |
| `printer_settings_screen.dart` | 113 | `ListView(` | Anak dinamis dari daftar printer terpasang; aman untuk daftar kecil, **gagal jika daftar besar** |

Tidak ada `ListView`/`GridView` tanpa builder pada daftar yang berpotensi besar (home menggunakan `GuestGridView`/`GuestListView` yang pakai builder/separated). Perlu perhatian: `printer_settings_screen.dart` jika daftar printer bisa tumbuh.

### 4.2 FutureBuilder / StreamBuilder

Tidak ada `FutureBuilder` atau `StreamBuilder` di `lib/`. Semua data async menggunakan Riverpod `FutureProvider`. Tidak ada rebuild berlebihan dari FutureBuilder yang tidak terkontrol.

### 4.3 Objek Berat di `build()`

Tidak ada objek berat yang terinstansiasi ulang di `build()` yang terdeteksi. Widget statistik menggunakan `FutureProvider` yang di-cache Riverpod.

- `pdf_card_extract_screen.dart:282` — `Image.memory(_preview!)`: satu pratinjau gambar, bukan dalam daftar berulang. Aman.
- `badge_preview.dart` — `ui.PictureRecorder`/`TextPainter` ada di `renderToImage()` (async, di luar `build`). Aman.
- `badge_thermal_renderer.dart:215` — `img.decodeImage(bytes)` di renderer cetak, bukan di `build` widget. Aman.
- Tidak ada `rootBundle.load`, `File().readAsBytes`, atau decode gambar besar langsung di dalam `build()`.

### 4.4 Rebuild Berlebihan

`setState` tersebar hanya pada state UI lokal: `_busy`, `_selectionMode`, `_selectedIds`, torch/zoom, `_pageLimit` (paging +20 per muatan). Tidak ada `setState` memaksa rebuild daftar panjang pada setiap item.

- `home_screen.dart:58, 76` — `setState(() {})` pada perubahan controller pencarian: rebuild layar home setiap ketik **tanpa debounce**. Perhatian ringan — pertimbangkan debounce pada search controller.
- `_onRefresh` pakai `ref.invalidateGuestLists()` (Riverpod) — cakupan invalisasi terbatas.

### 4.5 Layout Overflow

Pencegahan overflow sudah diterapkan: `TextOverflow.ellipsis` di `badge_preview.dart`, `guest_tile.dart`, `qr_card_preview.dart`, `stats_screen.dart`, `csv_import_dialog.dart`, `home_app_bar_title.dart`; `ClipRRect` di `qr_card_preview.dart` dan `stats_screen.dart`. Tidak ada `OverflowBox` tanpa batas atau `Column` dalam `ListView` tanpa `Expanded` yang terlihat. Verifikasi visual runtime (overflow assertions) belum dilakukan — di luar cakupan read-only.

### 4.6 Keamanan Rilis (Android)

**AndroidManifest.xml:**
- Izin: CAMERA, INTERNET, BLUETOOTH (maxSdk 30), BLUETOOTH_ADMIN (maxSdk 30), BLUETOOTH_CONNECT, BLUETOOTH_SCAN. Semua sesuai fungsionalitas (printer thermal Bluetooth). Tidak ada izin berlebihan.
- `android.hardware.camera` required=true, autofocus required=false.
- `android:exported="true"` pada `MainActivity` — standar peluncur Flutter, wajar.
- `android:hardwareAccelerated="true"` — nyala.
- Tidak ada `android:debuggable="true"` keras, tidak ada `usesCleartextTraffic="true"`.
- `INTERNET` dipakai untuk sinkronisasi LAN lokal (server sinkron di `sync_service.dart`), bukan telemetri jarak jauh — perlu dokumentasi alasan izin di Play Store.

**build.gradle.kts:**
- `compileSdk = 37`, `minSdk`/`targetSdk` dari flutter.
- Release: `isMinifyEnabled = true`, `isShrinkResources = true`, ProGuard default + `proguard-rules.pro`.
- Signing release menggunakan `key.properties` berkas eksternal; tidak ada kunci keras dalam skrip.
- `key.properties` dan `local.properties` tercantum di `.gitignore` (root + `android/.gitignore`) — tidak ter-commit. Jika `key.properties` tidak ada, fallback ke debug signing — risiko jika sengaja build release tanpa kunci.

**Kode Dart:**
- Tidak ada hardcoded API key, token, atau password. `QR_ENCRYPTION_KEY` dari environment via `const String.fromEnvironment`.
- `sync_service.dart` menggunakan token acak 128-bit per sesi, enkripsi AES-256-CBC untuk body sinkron, plaintext ditolak 400. String `"token"` di `sync_service.dart` / `sync_protocol.dart` adalah token pairing runtime (hasil generate saat menjalankan host sinkron), bukan kunci yang dikomit.

### 4.7 Temuan Fase 4

| # | Temuan | Severitas | Lokasi | Rekomendasi |
|---|--------|-----------|--------|-------------|
| C1 | `GridView.builder` / `ListView.separated` digunakan untuk daftar besar. | — | `guest_grid_view.dart`, `guest_list_view.dart`, `stats_screen.dart` | — |
| C2 | Tidak ada `FutureBuilder`/`StreamBuilder`; Riverpod digunakan konsisten. | — | — | — |
| C3 | Tidak ada kunci/token hardcoded. | — | `qr_crypto.dart`, `sync_service.dart` | — |
| C4 | Release build: minify + shrink resources + ProGuard. | — | `build.gradle.kts` | — |
| C5 | Beberapa `ListView(` biasa pada layar kecil (sync, csv_convert, pdf_extract). | Rendah | `sync_screen.dart:363,389`, `csv_convert_screen.dart:287`, `pdf_card_extract_screen.dart:325` | Ganti dengan `.builder` jika daftar dapat pertumbuh besar di masa depan. |
| C6 | `android:allowBackup` tidak ditetapkan eksplisit. | Rendah | `AndroidManifest.xml` | Tetapkan `android:allowBackup="false"` untuk mencegah backup data SQLite via adb. |
| C7 | Fallback debug signing jika `key.properties` hilang. | Sedang | `build.gradle.kts` | Pastikan release build selalu menggunakan kunci rilis yang benar. |
| C8 | `printer_settings_screen.dart` `ListView` dengan anak dinamis dari daftar printer. | Rendah | `printer_settings_screen.dart:113` | Ganti dengan `ListView.builder` jika daftar printer bisa tumbuh besar. |
| C9 | `home_screen.dart` rebuild setiap ketik pada pencarian tanpa debounce. | Rendah | `home_screen.dart:58, 76` | Tambahkan debounce pada search controller. |
| C10 | Overflow verifikasi runtime belum dilakukan (di luar read-only). | Info | — | Uji layar pada ukuran kecil, aktifkan overflow assertions. |
| C11 | `key.properties` sudah di `.gitignore` (root + android). | — | `.gitignore` | Tidak ada tindakan. |
| C12 | Izin `INTERNET` perlu dokumentasi alasan untuk Play Store. | Info | `AndroidManifest.xml` | Dokumentasikan alasan izin INTERNET dan Bluetooth. |

---

## Fase 5 — Hasil Akhir & Daftar Tindakan

### 5.1 Rekap Severitas

| Severitas | Jumlah | Temuan |
|-----------|--------|--------|
| Kritis | 0 | — |
| Sedang | 1 | C7 — fallback debug signing release (`build.gradle.kts`) |
| Rendah | 8 | B3, B4, C5, C6, C8, C9 + format issues |
| Info | 2 | C10 (overflow runtime), C12 (INTERNET permission docs) |

Total: 15 temuan, 0 kritis, 6 sedang, 7 rendah, 2 info.

### 5.2 Daftar Tindakan (Checklist)

**Prioritas tinggi (segera):**

- [ ] **C7** — Pastikan `key.properties` tersedia dan digunakan untuk semua build release; hindari fallback debug signing.
- [ ] **D1** — Perbaiki swipe hapus di `guest_list_view.dart`: pakai `ref.invalidateGuestLists()` di try dan catch, `setState` untuk `isDeleting` (mencegah ghost delete).
- [ ] **D2–D5** — Tambah guard `if (!mounted) return;` sebelum `setState` pasca `await` di `_pickLogo` (badge_designer), `_exitSelection` (home), 3× di `_pickAndParseCsv` dan `_saveAll` (import).
- [ ] **B4** — Jalankan `dart format .` di semua file yang terdeteksi (15 file).

**Prioritas menengah:**

- [ ] **A1** — Naikkan `qr` ke `^4.0.1` di `pubspec.yaml` atau jalankan `dart pub upgrade --major-versions`.
- [ ] **B3** — Ganti penggunaan `!.` setelah null check dengan null-aware operator atau early return di file-file yang teridentifikasi.
- [ ] **C5** — Ganti `ListView(` biasa dengan `.builder` pada layar yang daftarnya dapat tumbuh besar (`sync_screen`, `csv_convert_screen`, `pdf_card_extract_screen`).
- [ ] **C6** — Tetapkan `android:allowBackup="false"` di `AndroidManifest.xml` untuk mencegah backup data SQLite via adb.
- [ ] **C8** — Ganti `printer_settings_screen.dart` `ListView` dengan `ListView.builder` jika daftar printer bisa tumbuh besar.
- [ ] **C9/D6** — Tambahkan debounce (atau hapus `setState`) pada search controller `home_screen.dart`.

**Prioritas rendah (pemeliharaan):**

- [ ] Perbarui dependensi transitif yang lebih baru tersedia (archive, bidi, cross_file, dll.).
- [ ] Perbarui `AGENTS.md` jika ada perubahan arsitektur atau dependensi signifikan.
- [ ] **D7** — Hapus field mati `_isExporting` di `badge_designer_screen.dart`.
- [ ] **C10** — Verifikasi overflow runtime pada layar ukuran kecil (di luar cakupan audit read-only).
- [ ] **C12** — Dokumentasikan alasan izin `INTERNET` dan Bluetooth untuk listing Play Store.

### 5.3 Catatan

Audit dilakukan secara read-only. Tidak ada file `lib/`, `test/`, `android/`, `ios/`, atau `pubspec.yaml` yang dimodifikasi. Hasil audit ini adalah dasar untuk perbaikan selanjutnya; silakan pilih batch yang akan dieksekusi terlebih dahulu.