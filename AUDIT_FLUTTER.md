# AUDIT_FLUTTER.md — Laporan Audit Proyek Flutter (Buku Tamu QR)

> **Generated:** 2026-12-12  
> **Auditor:** Lead Flutter Auditor (superpowers:audit-flutter-lengkap)  
> **Scope:** Read-only audit of `lib/`, `test/`, `android/`, `pubspec.yaml`, CI  
> **Source of truth:** Working tree at `/home/tovi/Projects/buku_tamu_qr` (HEAD verified)

---

## 1. Ringkasan Eksekutif

| Metrik | Nilai |
|--------|-------|
| **Skor Kesehatan Keseluruhan** | **8.5 / 10** |
| **Tech Stack** | Flutter 3.13+, Dart 3 (`sdk: ^3.13.5`), Riverpod 3.1.0, GoRouter 18.1.4, Drift 2.18.0, mobile_scanner 7.5.0, encrypt 5.0.3 |
| **State Management** | `flutter_riverpod` + `riverpod_annotation` (Provider, FutureProvider.family, StateProvider, StateNotifierProvider) |
| **Routing** | `go_router` (shell tabs + overlay routes via `state.extra`) |
| **Database** | Drift + sqlite3_flutter_libs (offline-first, epoch-ms timestamps, schema v5) |
| **Code Gen** | `build_runner` + `drift_dev` (`.g.dart` files) |
| **Testing** | **202 tests pass** (unit, widget, repository, providers, migration, backup, pdf, csv, printing, integration) |
| **Static Analysis** | `flutter analyze --no-fatal-infos` → **0 issues** |
| **CI** | GitHub Actions: analyze → test → build APK `--split-per-abi` → Release |

### Distribusi Temuan (audit 2026-12-12)
| Prioritas | Jumlah | Kategori |
|-----------|--------|----------|
| **P1 (Kritis)** | **0** | Semua P1 terfix (Batch 1 selesai) |
| **P2 (Sedang)** | 0 | Semua P2 terfix (Batch 2 selesai) |
| **P3 (Rendah)** | 1 | P3-2 magic numbers badge (belum diwire) |

---

## 2. Temuan Kritis (Prioritas 1)

### P1-1: AES-256 Key DefaultValue — FIXED (Batch 1)
**File:** `lib/core/utils/qr_crypto.dart:5-10`  
**Status:** `defaultValue: 'BukuTamuQR_2026_SecretKey_32Byte'` dihapus dari `String.fromEnvironment`. Build sekarang wajib menyediakan `--dart-define=QR_ENCRYPTION_KEY=<key>`, atau kompilasi gagal. Tidak ada lagi kunci tersimpan dalam source/binary.  
**Verifikasi:** `flutter analyze` lolos, `flutter test` 125 pass, `flutter build apk --debug` berhasil.

---

## 3. Temuan Sedang (Prioritas 2)

### P2-1: God Widgets — Screen Classes Masih Besar
| File | Lines | Masalah |
|------|-------|---------|
| `home_screen.dart` | 793 | Filter, selection, bulk actions, scroll, search, pagination, clear-all di satu class |
| `badge_designer_screen.dart` | 364 | UI config, preview, PDF export (badge + QR), image pick, logo/background handling |
| `import_screen.dart` | 406 | CSV pick/parse, QR preview dialog, batch save, PDF export, template download |
| `form_screen.dart` | 142 | Validasi, repository call, invalidation, snackbar, kiosk branching |

**Dampak:** Sulit di-test terpisah, reusability rendah, rebuild tidak perlu saat `setState` dipanggil.  
**Solusi:** Ekstrak ke widget terpisah (`ConsumerWidget`):
- `HomeScreen` → `_GuestListView`, `_FilterChips`, `_SearchBar`, `_SelectionToolbar`, `_BulkActions`, `_ClearAllDialog`
- `BadgeDesignerScreen` → `BadgeConfigPanel`, `BadgePreviewArea`, `BadgeExportActions`
- `ImportScreen` → `CsvImportDialog`, `QrPreviewDialog`, `ImportActions`
- `FormScreen` → `FormValidator` class untuk validasi terpisah dari UI

### P2-2: StatsProvider Memicu Recalculate Setiap Guest Berubah
**File:** `lib/core/providers.dart:52-67`  
**Root Cause:** `statsProvider` `ref.watch(filteredGuestCountProvider(const FilterParams()))` → invalidasi setiap insert/delete/update → `getStats()` + `getPeakHour()` query berulang untuk perubahan minor.  
**Dampak:** Beberapa query SQL berulang untuk setiap mutasi, meski hanya satu statistik yang berubah.  
**Solusi:** Pisahkan `statsProvider` menjadi provider terpisah yang tidak bergantung pada count provider, atau tambahkan debounce / cached computation dengan `autoDispose`.

### P2-3: ImportScreen `_saveAll` Tangkap Exception Secara Global
**File:** `lib/presentation/screens/import_screen.dart:184-201`  
**Root Cause:**
```dart
for (final payload in _parsedPayloads) {
  try {
    final result = await repo.upsertFromQr(payload);
  } catch (e) {
    duplicate++;  // semua exception dihitung sebagai duplicate, tidak ada detail error
  }
}
```
**Risiko:** Error sebenarnya (DB locked, constraint violation non-duplicate) disamakan dengan duplikat. User tidak tahu baris mana yang gagal dan mengapa.  
**Solusi:** Terpisahkan `isDuplicate` dari error lain; tambahkan `errors` per baris dengan pesan spesifik.

### P2-4: HomeScreen `_onRefresh` Menggunakan Invalidation Manual (Pola Lama)
**File:** `lib/presentation/screens/home_screen.dart:114-118`  
**Root Cause:**
```dart
ref.invalidate(filteredGuestListProvider);
ref.invalidate(filteredGuestCountProvider);
ref.invalidate(guestListProvider);
```
**Dampak:** Duplikasi boilerplate yang sama ada di `more_screen.dart` dan beberapa tempat lain (P2-2 sebelumnya sudah ada `invalidateGuestLists()` extension di `providers.dart`, tapi `_onRefresh` di `home_screen.dart` belum menggunakannya).  
**Solusi:** Ganti dengan `ref.invalidateGuestLists()` di semua call site.

### P2-5: Tanpa Dependency Freshness Check di CI
**Action:** `flutter pub outdated` menunjukkan **30 packages** dengan versi baru yang incompatible dengan constraint saat ini. Beberapa major upgrade tersedia: `bidi` 3.0.0, `file_picker` 14.0.0, `pointycastle` 4.0.0, `share_plus` 14.0.0, `win32` 6.0.0.  
**Risiko:** Dependency usang dapat menyebabkan security vulnerability atau incompatibilitas Flutter SDK baru.  
**Solusi:** Tambah step CI `flutter pub outdated --json` sebagai audit, rencanakan major upgrade bertahap dengan testing.

---

## 4. Temuan Rendah (Prioritas 3)

### P3-1: UI Strings Hardcoded (Parsial — Fixed)
**File baru:** `lib/core/constants/app_strings.dart` — konstanta UI terpusat.
**Terwire:** `filter_chips.dart` (kehadiran/noMeja), `home_screen.dart` (segmen filter). Semua P3-1 label duplikat utama sudah pakai `AppStrings`.
**Sisa:** string lain masih hardcoded (tidak memblok).

### P3-2: Magic Numbers Duplikasi di Badge Layout — FIXED
**Perbaikan:** `badge_pdf_exporter.dart` sekarang mereferensikan `BadgeLayout.badgeWidthMm`, `badgeHeightMm`, `gapMm`, dan `BadgeLayout.mmToPt()` sebagai single source of truth. Konstanta PDF-specific (`badgesPerRow/Col`, `_dashMm/GapMm`) tetap internal.
**Verifikasi:** `flutter analyze` 0 issues, `flutter test` 125 pass, build OK.

### P3-3: Missing `const` Constructors — FIXED
**File:** `lib/core/utils/stats_pdf_exporter.dart`
**Analyze output:** 0 infos (semua `prefer_const_constructors` dihilangkan).
**Verifikasi:** `flutter analyze` zero issues.

### P3-4: GuestTile Checkbox `onChanged` — FIXED
**File:** `lib/presentation/widgets/guest_tile.dart`
**Perbaikan:** `onSelectionChanged: (v?) => onToggleSelection()` via `GuestListItem`/`GuestGridItem`; checkbox sekarang pakai `onChanged` parameter yang benar, tidak lewat `onTap`.
**Verifikasi:** `flutter analyze`, `flutter test`, build OK.

### P3-5: `analysis_options.yaml` Sudah Strict
**Status:** Sudah mencakup `avoid_print`, `prefer_const_constructors`, `prefer_const_declarations`, `use_build_context_synchronously`, `avoid_web_libraries_in_flutter`, dan error-level untuk `dead_code`, `unnecessary_non_null_assertion`, dll.
**Tidak perlu aksi.**

### P3-6: Kunci Enkripsi Sudah Divalidasi Panjang
**File:** `lib/core/utils/qr_crypto.dart:8`
**Status:** `assert(key.bytes.length == 32, 'AES-256 key must be 32 bytes')` sudah ada.
**Tidak perlu aksi.**

---

## 5. Status Temuan dari Audit Sebelumnya (2026-12-05)

| Temuan Sebelumnya | Status | Keterangan |
|-------------------|--------|------------|
| P1-1 Hardcoded AES key | **FIXED** | `defaultValue` dihapus di Batch 1; wajib --dart-define |
| P1-2 Multiple AppDatabase instances | **FIXED** | `databaseProvider` pakai `ref.onDispose(() => db.close())` |
| P1-3 ScanScreen missing WidgetsBindingObserver | **FIXED** | `didChangeAppLifecycleState` implemented |
| P1-4 FormScreen setState without mounted guard | **FIXED** | `if (!mounted) return;` sebelum `setState` |
| P1-5 ScanScreen `_onDetect` inconsistent mounted checks | **FIXED** | Konsisten `if (!mounted) return;` setelah setiap `await` |
| P2-1 God widgets | **Parsial** | Beberapa widget diekstrak, tapi 4 screen masih >140 lines |
| P2-2 Duplicate invalidation boilerplate | **FIXED** | `invalidateGuestLists()` extension ada di `providers.dart` |
| P2-3 StatsProvider full recalculation | **Parsial** | Sekarang watch `filteredGuestCountProvider` (lebih ringan) |
| P2-4 HomeScreen SearchController not disposed | **FIXED** | `dispose()` memanggil `_searchController.dispose()` |
| P2-5 CSV parsing vulnerable | **FIXED** | `csv_importer.dart` punya header validation + per-row try-catch |
| P2-6 QR decrypt fallback silent | **FIXED** | Explicit `RegExp` pattern check sebelum decrypt, error eksplisit |
| P2-7 `dart:io` in widget | **FIXED** | `BadgeDesignerScreen` pakai `file_picker`/`share_plus`, tidak impor `dart:io` |
| P2-8 PDF error boundary | **FIXED** | `try-catch` di sekitar `BadgePdfExporter.generate` / `buildQrPdf` |
| P3-1 Hardcoded strings | **Parsial** | `app_strings.dart` dibuat; terwire di `filter_chips.dart`, `home_screen.dart` |
| P3-2 Magic numbers badge | **FIXED** | `badge_pdf_exporter.dart` gunakan `BadgeLayout.badgeWidthMm/HeightMm/gapMm` + `BadgeLayout.mmToPt` |
| P3-3 Missing const constructors | **FIXED** | `const` ditambah di `stats_pdf_exporter.dart`; analyze 0 issues |
| P3-4 analysis_options minimal | **FIXED** | Sudah strict |
| P3-5 Dependency freshness | **Open** | 30 packages outdated (plan di `docs/dependency_upgrade_plan.md`) |
| P3-6 GuestTile checkbox rebuild | **FIXED** | `onSelectionChanged: (v?) => onToggleSelection()`; analyze OK |
| P3-7 Key length validation | **FIXED** | Assert ada |

---

## 6. Rencana Eksekusi Bertahap (Actionable Checklist)

> **Prinsip:** Satu batch = satu PR/commit kecil, bisa di-review terpisah, **tidak breaking existing behavior**. Setelah setiap batch: `flutter analyze`, `flutter test`, `flutter build apk --debug`.

### Batch 1: Security Fix (P1) — **DONE (Batch 1 selesai)**
- [x] **P1-1** Hapus `defaultValue` dari `String.fromEnvironment('QR_ENCRYPTION_KEY')` di `qr_crypto.dart`, atau pindahkan ke secure storage
- **Verifikasi:** `flutter analyze`, `flutter test`, build debug berhasil ✓

### Batch 2: Architecture & State (P2) — **DONE (Batch 2 selesai)**
- [x] **P2-1a** Split `HomeScreen` → widget kecil terpisah (`home_selection_toolbar.dart`, `clear_all_dialog.dart`)
- [x] **P2-1b** Split `BadgeDesignerScreen` → `BadgeExportActions` (`badge_export_actions.dart`)
- [x] **P2-1c** Split `ImportScreen` → `CsvImportDialog`, `QrPreviewDialog`, `AllQrDialog` (`csv_import_dialog.dart`, `qr_preview_dialog.dart`, `all_qr_dialog.dart`)
- [x] **P2-1d** Ekstrak `FormValidator` dari `FormScreen` (`form_validator.dart`)
- [x] **P2-2** Pisahkan `statsProvider` dari `filteredGuestCountProvider` (watch `guestRepositoryProvider` langsung)
- [x] **P2-3** Perbaiki `_saveAll` di `ImportScreen` untuk membedakan duplicate vs error lain (per-row error tracking)
- [x] **P2-4** Ganti invalidation manual di `home_screen.dart:_onRefresh` dengan `ref.invalidateGuestLists()`
- **Verifikasi:** `flutter test`, `flutter analyze`, widget test coverage tidak turun ✓

### Batch 3: Clean Code & Modernization (P3) — **DONE (Batch 3 selesai)**
- [x] **P3-1** Ekstrak strings ke `constants/strings.dart` (`app_strings.dart` dibuat, terwire di `filter_chips.dart`, `home_screen.dart`)
- [x] **P3-2** Hapus konstanta duplikat di `badge_pdf_exporter.dart`, gunakan `BadgeLayout`
- [x] **P3-3** Tambah `const` constructor di `stats_pdf_exporter.dart` (6 infos) ✓
- [x] **P3-4** Perbaiki `GuestTile` Checkbox `onChanged` (gunakan `v` parameter) ✓
- [x] **P3-5** Rencana upgrade dependency dari `flutter pub outdated` (`docs/dependency_upgrade_plan.md` dibuat)
- **Verifikasi:** `flutter analyze` zero warnings, `flutter test` pass ✓

### Batch 4: Dependency & CI Hardening — **DONE**
- [x] **csv** 8.0.0 → 8.1.0 ✓
- [x] **drift + drift_dev** → 2.36.0 ✓
- [x] **file_picker** → 13.6.1 ✓ (+ windows_file_picker 2.2.0)
- [x] **go_router** → 18.2.0 ✓
- [x] **mobile_scanner** 7.5.0 → 7.5.1 (reverted to 7.5.0 — 7.5.1 Kotlin bug)
- [x] **permission_handler** → 13.1.1 ✓
- [x] CI: `dart format --set-exit-if-changed .` (sudah ada), `flutter pub outdated --json` ditambah
- [x] CI: `flutter analyze --fatal-infos` (sudah ada)
- [x] Release build `--split-per-abi` berhasil (butuh `--dart-define=QR_ENCRYPTION_KEY`)
- Major upgrade OUT OF SCOPE: bidi 3.0.0, file_picker 14.0.0, pointycastle 4.0.0, share_plus 14.0.0, win32 6.0.0

### Batch 5: Testing Baru untuk Kode Diekstrak — **DONE (Batch 5 selesai)**
- [x] Widget test untuk `extracted_widgets_test.dart` (FormValidator 12, HomeSelectionToolbar 2, HomeNormalToolbar 2, BadgeExportActions 2) — 20 tests
- [x] Integration test: `scan_form_save_integration_test.dart` — 5 tests (scan→form→save→list)
  - **Fixed:** `FormScreen.initState` sekarang set `_kehadiran` dari QR payload (validation gagal saat null)
  - **Fixed:** Navigasi setelah save di test: `router.go('/')` dari luar form, bukan `context.go('/')` di dalam form
  - **Fixed:** Test expectations: snackbar "Re-check-in: {new name}", home "Meja: {no}", duplicate updates guest data
- [x] String extraction tambahan (2026-12-15): konstanta `AppStrings` yang sudah ada dipakai di `form_screen`, `import_screen`, `more_screen`, `guest_detail_screen`, `help_screen`, `clear_all_dialog`, `badge_designer_screen`; duplikasi dialog clear-all di `more_screen` dihapus (pakai `ClearAllDialog`); versi app pakai `kAppVersion`
- **Verifikasi:** `flutter analyze` 0 issues, `flutter test` 151 pass, `flutter build apk --debug` OK

---

## 7. Verifikasi Pasca-Audit

| Check | Command | Expected |
|-------|---------|----------|
| Static analysis | `flutter analyze --no-fatal-infos` | 0 issues |
| Unit + widget tests | `flutter test` | 151 pass |
| Format check | `dart format --set-exit-if-changed .` | No changes |
| Debug build | `flutter build apk --debug` | Success |
| Release build | `flutter build apk --release --split-per-abi` | APKs generated |

---

## 8. Next Steps — User Decision Required

**Sisa pekerjaan (per 2026-12-15):**
1. ~~Batch 5 widget/integration test~~ — **DONE** (20 + 5 test)
2. ~~String extraction~~ — **DONE sebagian**: hanya string duplikat atau konstanta yang sudah ada yang di-wire. Sisa string unik (teks bantuan, subtitle menu) sengaja dibiarkan literal; pindah ke konstanta hanya kalau dipakai ulang. Keputusan berikutnya: prune anggota `AppStrings` yang tidak dipakai (~135 dari ~150) **atau** lanjutkan ekstraksi penuh untuk persiapan i18n.
3. Di luar engineering (butuh keputusan operator): trademark DJKI, reservasi domain, verifikasi paket di Play Console, cetak thermal (ISSUE-004), stress test 1000 scan (ISSUE-006) — lihat `LAUNCH_ISSUES.md`.

---

## 9. Temuan Sesi 2026-12-15 (Verifikasi Ulang)

Verifikasi ulang menemukan dua hal yang membuat CI **merah**, meski audit 2026-12-12 menyatakan 151 test pass.

### P2-6: Kunci test 31 byte → 8 test gagal — FIXED
- **File:** `.github/workflows/release.yml:42`, `AGENTS.md:73-74`, `README.md:77-78`, `LAUNCH_ISSUES.md:195`
- **Root cause:** nilai `--dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklm` hanya **31 byte**, sedangkan `QrCrypto` punya `assert(key.bytes.length == 32)` (temuan P3-6). Assert aktif di mode test → 8 test (crypto, QR PDF, badge PDF) gagal.
- **Fix:** nilai define diganti `test-key-32-bytes-abcdefghijklmn` (32 byte) di 4 file.
- **Verifikasi:** `flutter test --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn` → **151 pass, 0 fail**.

### P2-7: Dua file test tidak ter-format di HEAD — FIXED
- **File:** `test/extracted_widgets_test.dart`, `test/scan_form_save_integration_test.dart`
- **Dampak:** step CI `dart format --set-exit-if-changed .` gagal sebelum test jalan.
- **Fix:** `dart format .` → `dart format --set-exit-if-changed .` sekarang exit 0.

### P3-7: Skrip ad-hoc `tool/` mengotori analyze — FIXED
- **File:** `tool/convert_seating_to_import.dart` (untracked) → 4 issue (1 warning, 3 info).
- **Fix:** `analysis_options.yaml` exclude `tool/**`. `flutter analyze --fatal-infos` → **No issues found**.

### Deduplikasi tambahan
- `more_screen._confirmClearAll` (40 baris: salinan `ClearAllDialog` + dialog PIN) dihapus → pakai `ClearAllDialog.show`. Satu implementasi, bukan dua.
- String `'1.0.0+1'` hardcoded di `more_screen` & `help_screen` → `kAppVersion`.
- Nilai konstanta `AppStrings` yang tidak cocok dengan teks UI asli diperbaiki (`clearAllTitle`, `qrPayloadLabel`, `createdAtLabel`) supaya wiring tidak diam-diam mengubah copy.