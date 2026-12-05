# AUDIT_FLUTTER.md — Laporan Audit Proyek Flutter (Buku Tamu QR)

> **Generated:** 2026-12-04  
> **Auditor:** Lead Flutter Auditor (superpowers:audit-flutter-lengkap)  
> **Scope:** Read-only audit of `lib/`, `test/`, `android/`, `pubspec.yaml`, CI

---

## 1. Ringkasan Eksekutif

| Metrik | Nilai |
|--------|-------|
| **Skor Kesehatan Keseluruhan** | **7.5 / 10** |
| **Tech Stack** | Flutter 3.13+, Dart 3, Riverpod 3.1, GoRouter 18.1, Drift 2.18, mobile_scanner 7.5, encrypt 5.0 |
| **State Management** | `flutter_riverpod` + `riverpod_annotation` (Provider, FutureProvider.family, StateProvider) |
| **Routing** | `go_router` (StatefulShellRoute.indexedStack + overlay routes) |
| **Database** | Drift + sqlite3_flutter_libs (offline-first, epoch-ms timestamps) |
| **Code Gen** | `build_runner` + `drift_dev` (`.g.dart` files) |
| **Testing** | 72 tests pass (unit, widget, repository, providers, migration) |
| **Static Analysis** | `flutter analyze --no-fatal-infos` → **No issues found** |
| **CI** | GitHub Actions: analyze → test → build APK `--split-per-abi` → Release |

### Distribusi Temuan

| Prioritas | Jumlah | Kategori |
|-----------|--------|----------|
| **P1 (Kritis)** | 5 | Crash potential, memory leak, security |
| **P2 (Sedang)** | 8 | Architecture, state management, performance |
| **P3 (Rendah)** | 7 | Clean code, modernization, dependencies |

---

## 2. Temuan Kritis (Prioritas 1)

### P1-1: Hardcoded AES-256 Key in Source Code
**File:** `lib/core/utils/qr_crypto.dart:5`  
**Root Cause:** Kunci enkripsi 32-byte ditulis langsung sebagai string literal:
```dart
static final Key _key = Key.fromUtf8('BukuTamuQR_2026_SecretKey_32Byte');
```
**Risiko:** Kunci terekspos di binary terkompilasi (Dart AOT snapshot), repo Git, dan dapat diekstrak via reverse engineering. Jika QR code terenkripsi bocor, attacker bisa dekripsi semua payload historis.
**Solusi:**
- Pindahkan key ke *secure storage* (Android Keystore / iOS Keychain) via `flutter_secure_storage` atau native platform channel.
- Atau gunakan *key derivation* (PBKDF2/Argon2) dari user-supplied passphrase + salt per-device.
- Minimal: load key dari `--dart-define` / environment variable saat build (`String.fromEnvironment('QR_ENCRYPTION_KEY')`).

### P1-2: Multiple AppDatabase Instances Pointing to Same SQLite File
**File:** `lib/core/providers.dart:9-11`  
**Root Cause:** `databaseProvider` membuat `AppDatabase()` baru setiap kali provider di-instansiasi. Riverpod `Provider` memang cache per `ProviderContainer`, tetapi:
- Di test: `ProviderScope` baru → database baru → drift warning *"created the database class AppDatabase multiple times"*
- Di production: aman (satu `ProviderScope`), tapi pola ini rawan jika future refactor menambahkan nested `ProviderScope`.
**Bukti:** Output test menunjukkan stack trace drift warning panjang (lihat `test/widget_test.dart` run).
**Solusi:**
```dart
// Gunakan Provider.autoDispose atau singleton manual
final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(() => db.close());
  return db;
});
```
Atau buat `AppDatabase` sebagai singleton di `main.dart` sebelum `ProviderScope`.

### P1-3: ScanScreen Missing WidgetsBindingObserver for Camera Lifecycle
**File:** `lib/presentation/screens/scan_screen.dart`  
**Root Cause:** AGENTS.md (line 122-125) mewajibkan `WidgetsBindingObserver` + `didChangeAppLifecycleState` untuk start/stop camera saat app background/foreground. Implementasi saat ini hanya pakai `initState`/`dispose` dan `controller?.stop()` manual di `_onDetect`.
**Risiko:** Saat user tekan Home/recent apps, camera tidak di-release → resource leak, crash pada resume, atau kamera "stuck" di device tertentu.
**Solusi:** Implementasikan:
```dart
class _ScanScreenState extends State<ScanScreen> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _requestPermissionAndInitialize();
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) {
      controller?.stop();
    } else if (state == AppLifecycleState.resumed) {
      controller?.start();
    }
  }
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    controller?.dispose();
    super.dispose();
  }
}
```

### P1-4: FormScreen setState Without mounted Guard Before Async
**File:** `lib/presentation/screens/form_screen.dart:46`  
**Root Cause:**
```dart
setState(() => _isSaving = true);  // No `if (mounted)` guard
try {
  await ref.read(...).upsertFromQr(...);  // async gap
```
Jika user pop/navigate away sebelum `await` selesai, `setState` pada widget unmounted → crash *"setState() called after dispose()"*.
**Catatan:** `catch`/`finally` block sudah pakai `if (mounted)` (line 91), tapi `setState` awal tidak.
**Solusi:** Tambah `if (!mounted) return;` sebelum `setState`, atau pindah `setState` ke dalam `try` setelah validasi sync.

### P1-5: ScanScreen _onDetect Inconsistent mounted Checks After await
**File:** `lib/presentation/screens/scan_screen.dart:62-78`  
**Root Cause:** Beberapa `await` diikuti `if (!mounted) return;`, tapi tidak konsisten:
```dart
await controller?.stop();
if (!mounted) return;  // ✓ ada
await context.push(...);  // navigation async
if (mounted) { await controller?.start(); }  // ✓ ada tapi beda pola
```
**Risiko:** Race condition saat user cepat navigate/close sheet.
**Solusi:** Standarkan pola `if (!mounted) return;` setelah **setiap** `await` yang melibatkan context/navigation.

---

## 3. Temuan Sedang (Prioritas 2)

### P2-1: God Widgets — Oversized Screen Classes
| File | Lines | Masalah |
|------|-------|---------|
| `home_screen.dart` | 1020 | Logic filter, selection, bulk actions, scroll, search, export semuanya di satu class |
| `badge_designer_screen.dart` | 790 | UI config, preview, PDF export, image capture, logo picker, grid layout |
| `import_screen.dart` | 567 | CSV parse, QR preview dialog, batch save, PDF export, template download |
| `form_screen.dart` | 190 | Validasi, copyWith, repository call, invalidation, snackbar |

**Dampak:** Sulit test, reusability rendah, cognitive load tinggi, rebuild tidak perlu saat `setState` dipanggil.
**Solusi:** Ekstrak ke widget terpisah:
- `HomeScreen` → `_GuestListView`, `_FilterChips`, `_SearchBar`, `_SelectionToolbar`, `_BulkActions`
- `BadgeDesignerScreen` → `BadgeConfigPanel`, `BadgePreviewArea`, `BadgeExportActions`
- `ImportScreen` → `CsvParser`, `QrPreviewDialog`, `ImportActions`
- Gunakan `ConsumerWidget`/`HookConsumerWidget` untuk scoped rebuild.

### P2-2: Duplicate Invalidation Boilerplate
**Files:** `form_screen.dart:62-64`, `import_screen.dart:195-197`, `home_screen.dart:702-704`, `more_screen.dart:106-108`, `badge_designer_screen.dart` (multiple)
**Pattern:**
```dart
ref.invalidate(filteredGuestListProvider);
ref.invalidate(filteredGuestCountProvider);
ref.invalidate(guestListProvider);
```
**Solusi:** Buat helper di `providers.dart` atau extension:
```dart
extension GuestProviders on WidgetRef {
  void invalidateGuestLists() {
    invalidate(filteredGuestListProvider);
    invalidate(filteredGuestCountProvider);
    invalidate(guestListProvider);
  }
}
```

### P2-3: StatsProvider Triggers Full Recalculation on Every Guest Change
**File:** `lib/core/providers.dart:52-67`  
**Root Cause:** `statsProvider` `ref.watch(guestListProvider)` → *invalidasi* `guestListProvider` (yang lagi-lagi trigger `filteredGuestListProvider`) → stats recompute **setiap** insert/delete/update.
**Dampak:** Query `getStats()` + `getPeakHour()` jalan berulang untuk perubahan minor.
**Solusi:** Gunakan `ref.watch(filteredGuestCountProvider(const FilterParams()).future)` atau buat provider terpisah yang hanya watch `guestListProvider` **tanpa** filter (sudah ada `guestListProvider`). Atau cache stats dengan `autoDispose` + debounce.

### P2-4: HomeScreen SearchController Not Disposed
**File:** `lib/presentation/screens/home_screen.dart` (field `_searchController`)  
**Root Cause:** `TextEditingController` dibuat di `initState` tapi **tidak** di-dispose di `dispose()`.
**Risiko:** Memory leak controller + listener.
**Solusi:** Tambah `_searchController.dispose()` di `override void dispose()`.

### P2-5: ImportScreen CSV Parsing Vulnerable to Malformed Input
**File:** `lib/presentation/screens/import_screen.dart:62-158` (`_parseCsv`)  
**Root Cause:** Parsing manual `CsvToListConverter` → akses index array tanpa bounds check yang ketat. Header case-insensitive OK, tapi:
- `row[headerIndex['id']!]` bisa throw `RangeError` kalau kolom hilang.
- `kehadiran` parsing `true/false/yes/no/ya/tidak/1/0` case-sensitive di beberapa path.
**Solusi:** Tambah validasi header wajib (`id`, `nama`) sebelum loop, gunakan `try-catch` per-row, log row yang gagal.

### P2-6: QR Payload Decryption Error Handling Swallows FormatException
**File:** `lib/domain/models/qr_payload.dart:22-46` (`fromJson`)  
**Root Cause:** `QrCrypto.decrypt` dilempar di `try-catch` yang nangkap `FormatException` → fallback ke plain JSON. Tapi kalau payload *benar-benar* terenkripsi tapi key salah/corrupt, error jadi "JSON salah" bukan "dekripsi gagal".
**Solusi:** Pisah alur: cek format `ivBase64:cipherBase64` dulu (regex `^[A-Za-z0-9+/]+={0,2}:[A-Za-z0-9+/]+={0,2}$`), baru coba decrypt. Kalau gagal decrypt → error eksplisit, jangan fallback diam-diam.

### P2-7: BadgeDesignerScreen Uses `dart:io` in Shared Widget Code
**File:** `lib/presentation/screens/badge_designer_screen.dart:1`  
**Root Cause:** `import 'dart:io';` di widget UI (line 1). AGENTS.md line 154: *"Import `dart:io` di kode shared; wrap di service"*.
**Risiko:** Build gagal di web (walau target Android-only, pola ini anti-pattern).
**Solusi:** Pindah file I/O (logo pick, save image) ke service class terpisah, inject via provider.

### P2-8: Missing Error Boundary for PDF Generation
**Files:** `lib/core/utils/qr_pdf_exporter.dart`, `lib/core/utils/badge_pdf_exporter.dart`  
**Root Cause:** `pdf.save()` bisa throw (OOM, font missing, layout overflow). Tidak ada `try-catch` di caller (`import_screen.dart:327`, `badge_designer_screen.dart`).
**Solusi:** Wrap `buildQrPdf`/`generate` di `try-catch`, tampilkan snackbar user-friendly.

---

## 4. Temuan Rendah (Prioritas 3)

### P3-1: Hardcoded UI Strings (No i18n/ARB)
**Files:** Seluruh `presentation/screens/*.dart`  
**Contoh:** `'Registrasi Tamu'`, `'Tamu berhasil disimpan'`, `'QR tidak valid'`, `'Hadir'`, `'Tidak Hadir'`.  
**Solusi:** Gunakan `intl` + ARB files (`flutter gen-l10n`), atau minimal ekstrak ke `constants/strings.dart`.

### P3-2: Magic Numbers in Badge Layout
**File:** `lib/core/layout/badge_layout.dart:10-14`  
```dart
static const double badgeWidthMm = 90;
static const double badgeHeightMm = 54;
static const double gapMm = 3;
```
Duplikasi di `qr_pdf_exporter.dart` dan `badge_pdf_exporter.dart`.
**Solusi:** Single source of truth → `core/constants/badge_specs.dart`.

### P3-3: Missing const Constructors
**Files:** `GuestTile`, `_StatCard`, `_DetailRow`, `_FilterChip`, `BadgePreview`, dll.  
**Dampak:** Rebuild tidak perlu, `const` constructor enable compile-time optimization.
**Solusi:** Tambah `const` di constructor dimungkinkan (field final, no runtime init).

### P3-4: analysis_options.yaml Minimal (Only flutter_lints)
**File:** `analysis_options.yaml`  
**Missing:** `avoid_print`, `prefer_const_constructors`, `prefer_const_literals`, `unnecessary_null_checks`, `use_build_context_synchronously`, `avoid_dynamic_calls`.
**Solusi:** Aktifkan strict lints:
```yaml
linter:
  rules:
    avoid_print: true
    prefer_const_constructors: true
    prefer_const_literals_to_create_immutables: true
    unnecessary_null_checks: true
    use_build_context_synchronously: true
    avoid_dynamic_calls: true
    prefer_single_quotes: true
```

### P3-5: No Dependency Freshness Check
**Action:** Jalankan `flutter pub outdated` dan review major version bumps (drift 2.18 → 2.x latest, riverpod 3.1 → 3.x latest, go_router 18.1 → 14.x latest). CI sebaiknya tambah step `dart pub deps --style=compact` untuk audit.

### P3-6: GuestTile Selection Checkbox Rebuilds Parent
**File:** `lib/presentation/widgets/guest_tile.dart:41-42`  
```dart
Checkbox(value: selected, onChanged: (_) => onTap?.call())
```
`onChanged` ignore value → parent `setState` → rebuild list. Cukup performa tapi pola `onChanged: (v) => onTap?.call()` lebih idiomatis.

### P3-7: QR Crypto Key Length Not Validated
**File:** `lib/core/utils/qr_crypto.dart:5`  
`Key.fromUtf8` menerima string apapun → key length tidak divalidasi 32 byte. Kalau string berubah panjang, `encrypt` package throw runtime.
**Solusi:** `assert(_key.length == 32, 'AES-256 key must be 32 bytes');` atau gunakan `Key.fromLength(32)`.

---

## 5. Rencana Eksekusi Bertahap (Actionable Checklist)

> **Prinsip:** Satu batch = satu PR/commit kecil, bisa di-review terpisah, **tidak breaking existing behavior**. Setelah setiap batch, jalankan `flutter analyze`, `flutter test`, `flutter build apk --debug`.

### Batch 1: Security & Crash Fixes (P1) — **Week 1**
- [ ] **P1-1** Move AES key to `--dart-define` / secure storage
- [ ] **P1-2** Fix `databaseProvider` singleton + `ref.onDispose` close
- [ ] **P1-3** Add `WidgetsBindingObserver` to `ScanScreen`
- [ ] **P1-4** Add `mounted` guard before first `setState` in `FormScreen._save`
- [ ] **P1-5** Standardize `mounted` checks in `ScanScreen._onDetect`
- **Verification:** `flutter test`, `flutter analyze`, manual test scan→background→foreground

### Batch 2: Architecture & Memory Leaks (P2 Critical) — **Week 1-2**
- [ ] **P2-4** Dispose `_searchController` in `HomeScreen.dispose()`
- [ ] **P2-2** Extract `invalidateGuestLists()` helper to `providers.dart`
- [ ] **P2-7** Move `dart:io` imports from `BadgeDesignerScreen` to service
- [ ] **P2-8** Wrap PDF generation in try-catch + user feedback
- **Verification:** `flutter test`, memory profile (DevTools) untuk leak controller

### Batch 3: God Widget Decomposition (P2-1) — **Week 2-3**
- [ ] **P2-1a** Split `HomeScreen` → `_GuestListView`, `_FilterChips`, `_SearchBar`, `_SelectionToolbar`
- [ ] **P2-1b** Split `BadgeDesignerScreen` → `BadgeConfigPanel`, `BadgePreviewArea`, `BadgeExportActions`
- [ ] **P2-1c** Split `ImportScreen` → `CsvParser`, `QrPreviewDialog`, `ImportActions`
- [ ] **P2-1d** Split `FormScreen` → extract validation logic to `FormValidator` class
- **Verification:** `flutter test`, `flutter analyze`, widget test coverage tidak turun

### Batch 4: State Optimization & Error Handling (P2 Remaining) — **Week 3**
- [ ] **P2-3** Optimize `statsProvider` (watch count only, or debounce)
- [ ] **P2-5** Harden CSV import validation (header check, per-row try-catch)
- [ ] **P2-6** Fix QR decrypt error handling (explicit format check before decrypt)
- **Verification:** `flutter test`, load test 1000+ guests, import malformed CSV

### Batch 5: Code Quality & Modernization (P3) — **Week 4**
- [ ] **P3-4** Upgrade `analysis_options.yaml` strict lints
- [ ] **P3-3** Add `const` constructors where possible
- [ ] **P3-2** Centralize badge specs constants
- [ ] **P3-7** Validate AES key length at init
- [ ] **P3-5** Run `flutter pub outdated`, plan dependency updates
- [ ] **P3-1** (Optional) Extract strings to ARB for future i18n
- **Verification:** `flutter analyze` zero warnings, `flutter test` pass

### Batch 6: Testing & CI Hardening (Post-Fix) — **Ongoing**
- [ ] Add integration test (`flutter_add_integration_test`) untuk flow: scan → form → save → list
- [ ] Add widget test untuk `ScanScreen` lifecycle (mock `WidgetsBindingObserver`)
- [ ] Add golden test untuk `GuestTile`, `BadgePreview`
- [ ] CI: add `dart format --set-exit-if-changed .` check
- [ ] CI: add `flutter analyze --fatal-infos` (strict)

---

## 6. Verifikasi Pasca-Audit

| Check | Command | Expected |
|-------|---------|----------|
| Static analysis | `flutter analyze --no-fatal-infos` | No issues |
| Unit + widget tests | `flutter test` | 72+ pass |
| Format check | `dart format --set-exit-if-changed .` | No changes |
| Debug build | `flutter build apk --debug` | Success |
| Release build (split) | `flutter build apk --release --split-per-abi` | 4 APKs generated |

---

## 7. Next Steps — User Decision Required

**Pilih batch mana yang ingin dieksekusi terlebih dahulu?**

1. **Batch 1 (Security & Crash Fixes)** — Highest ROI, blocks production release
2. **Batch 2 (Architecture & Memory Leaks)** — Stabilitas runtime
3. **Batch 3 (God Widget Decomposition)** — Maintainability, parallelizable
4. **Batch 4 (State Optimization)** — Performa skala besar
5. **Batch 5 (Code Quality)** — Technical debt, bisa incremental
6. **Semua batch berurutan** — Saya akan eksekusi satu per satu dengan verifikasi tiap step

> **Catatan:** Setelah Batch 1-2 selesai, rekomendasikan menambah `dart-add-unit-test` / `flutter-add-widget-test` untuk kode baru yang diekstrak (mis. `FormValidator`, `CsvParser`, `BadgeExportActions`).