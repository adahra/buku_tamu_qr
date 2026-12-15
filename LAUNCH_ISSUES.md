# Launch Sprint Issues — Target Jan 2-5 Launch

**Product**: Hadir (offline-first Flutter Android event check-in)
**Branch**: `launch-jan` from `main`
**Package**: `id.hadir.app` (terverifikasi di `build.gradle.kts`)
**Version**: `1.0.0+1`

---

## Epic: Brand & Identity (Week 1: Dec 2-8)

### ISSUE-001: Verify & Reserve Brand Assets
- [ ] Search Play Store for "Hadir" — confirm no identical app in Tools/Events category
- [x] Check `hadir.id` / `hadir.app` / `hadir.com` domain availability  (ketiganya sudah terdaftar)
- [ ] Quick DJKI trademark search (class 9, 42) for "Hadir"
- [ ] Reserve available domains (min `.id` + `.app`)
- [ ] Reserve Play Console package name `id.hadir.app`
- **Acceptance**: Decision doc with chosen name + package name + domain list

### ISSUE-002: Design App Icon & Brand Assets
- [x] Create app icon (512×512): QR frame + checkmark, indigo `#3F51B5` + amber `#FFB300`
- [x] Generate adaptive icon (foreground + background layers)
- [x] Create feature graphic (1024×500) for Play Store
- [x] Create phone/tablet screenshots templates (7 frames each)
- [x] Export all to `assets/brand/` + update `pubspec.yaml` icons
- **Acceptance**: Assets in repo, `flutter pub get` works, icon renders on device

### ISSUE-003: Update App Identity
- [x] `pubspec.yaml`: `name: hadir`, `package: id.hadir.app`, version `1.0.0+1`
- [x] `android/app/build.gradle.kts`: `namespace = "id.hadir.app"`, `applicationId = "id.hadir.app"`
- [x] `android/app/src/main/AndroidManifest.xml`: package attribute, app label "Hadir"
- [x] Update `lib/main.dart` MaterialApp title
- [ ] Verify `flutter build apk --debug` installs as "Hadir"
- **Acceptance**: App installs with correct name/package, no build errors

---

## Epic: Core Polish & Thermal Print (Week 2: Dec 9-15)

### ISSUE-004: Bluetooth Thermal Printer Integration — **implementasi selesai 2026-12-15, verifikasi hardware tertunda**
- [x] Dependencies: `print_bluetooth_thermal` + `esc_pos_utils_plus` + `image` + `qr` (`permission_handler` sudah ada). `esc_pos_bluetooth` ditolak: stale sejak 2021.
- [x] `PrintService` + port `PrinterTransport` (adapter Bluetooth + fake): `lib/core/printing/`
  - [x] Daftar printer Bluetooth paired + izin + status adapter
  - [x] Cetak badge: logo + nama + instansi + noMeja + QR raster (58/80 mm)
  - [x] Kegagalan dibedakan: permissionDenied / bluetoothOff / noPrinter / connectFailed / writeFailed / renderFailed
- [x] Tombol "Cetak badge" di `GuestDetailScreen` + tombol "Cetak Halaman Uji" di `PrinterSettingsScreen`; `BadgeDesignerScreen` punya ikon cetak uji
- [x] Layar `/printer`: pilih printer + lebar kertas, persist di `AppSettings`
- [ ] **Butuh hardware:** cetak nyata di Epson TM-m30 (58/80 mm), QR dipindai balik oleh app
- [ ] **Ditunda ke 004b:** adapter printer bawaan Sunmi (AIDL), cetak struk ringkasan, batch print
- **Acceptance:** byte stream + orkestrasi terbukti lewat test (202 test hijau); kebenaran cetak fisik belum bisa diklaim tanpa printer

### ISSUE-005: Badge Designer Polish
- [x] Fix QR size slider: persist to `BadgeConfig`, real-time preview update
- [x] Add logo upload (gallery) → store as base64 in config
- [x] Template presets: "Pernikahan Classic", "Seminar Corporate", "Ultah Minimalis"
- [x] Validate: text overflow handling (ellipsis, maxLines) on all fields
- [x] Export badge PDF: A4 2×5 grid (10 badges/page) with cut lines
- **Acceptance**: Designer produces print-ready PDF, preview matches output

### ISSUE-006: Offline Stress Test (1000+ Scans)
- [ ] Script: generate 1000 unique QR payloads → scan sequentially
- [ ] Measure: scan latency (target <500ms), DB insert time, memory usage
- [ ] Verify: no crashes, no duplicate inserts, UI stays responsive
- [ ] Test: app background/foreground during scanning (camera lifecycle)
- [ ] Document results + any optimizations needed
- **Acceptance**: 1000 scans complete <5 min, zero data loss, <200MB RAM

---

## Epic: Export & Reporting (Week 3: Dec 16-22)

### ISSUE-007: Per-Event PDF Report
- [ ] Create `EventReportExporter`:
  - [ ] Cover page: event name, date, location, total registered/attended
  - [ ] Summary: attendance rate, check-in timeline (hourly), no-show list
  - [ ] Detail: table (nama, instansi, meja, waktu scan, kehadiran)
  - [ ] Footer: generated timestamp, app branding
- [ ] Add "Export Laporan PDF" in `HomeScreen` AppBar + `StatsScreen`
- [ ] Share via `share_plus` (WhatsApp, Email, Drive)
- **Acceptance**: PDF opens correctly, data matches DB, prints cleanly A4

### ISSUE-008: CSV Import/Export Enhancement
- [x] Import: validate required columns (`id`, `nama`), skip duplicates (by `id` + `qrPayload`)
- [x] Import: preview dialog shows first 5 rows + error count before confirm
- [x] Export: include all fields + `scanned_at` (ISO8601) + `kehadiran` (ya/tidak)
- [x] Template CSV download button in `ImportScreen`
- **Catatan**: import memulihkan identitas (`id`, `idUnik`), nama, instansi, meja, dan kehadiran; `scanned_at` di-stamp ulang saat import.
- **Acceptance**: Round-trip export→import preserves all data, zero corruption

### ISSUE-009: Backup & Restore Database
- [ ] "Backup ke File" → exports SQLite + config JSON to `Downloads/Hadir/backup_<timestamp>.zip`
- [ ] "Restore dari File" → picks zip, validates schema, replaces DB (with confirmation)
- [ ] Auto-backup prompt on app update (version change detection)
- **Acceptance**: Restore on fresh install recovers all events + guests + config

---

## Epic: Onboarding & Store Assets (Week 4: Dec 23-29)

### ISSUE-010: First-Run Wizard (2-Minute Setup)
- [ ] Screen 1: Welcome + "Buat Acara Pertama" button
- [ ] Screen 2: Form event (nama, tanggal, lokasi, kapasitas) — validation
- [ ] Screen 3: Generate QR undangan → preview + "Bagikan ke WhatsApp"
- [ ] Screen 4: "Siap Scan!" → navigate to `ScanScreen`
- [ ] Persist `onboarding_completed` flag in `SharedPreferences`
- [ ] Skip option for returning users
- **Acceptance**: New user creates event + shares QR in <2 min, no crashes

### ISSUE-011: Play Store Listing Assets (Indonesian + English)
- [ ] Title: "Hadir — Check-in Acara Offline" (ID) / "Hadir — Offline Event Check-in" (EN)
- [ ] Short description (80 char): "Scan QR, catat tamu, cetak badge — tanpa internet"
- [ ] Full description: feature bullets, use cases (pernikahan, seminar, reuni), offline-first
- [ ] Screenshots (7): Home, Scan, Form, Designer, Report, Settings, Print
- [ ] Feature graphic (1024×500): tagline "Scan. Simpan. Selesai." + phone mockup
- [ ] Privacy Policy URL (hosted on Git Pages / `hadir.id/privacy`)
- [ ] Contact email: `support@hadir.id`
- **Acceptance**: All assets uploaded to Play Console, no policy violations

### ISSUE-012: In-App Help & Feedback
- [x] "Bantuan" menu: FAQ (offline mode, QR format, printer pairing, backup)
- [x] "Kirim Masukan" → opens email intent with device info pre-filled
- [x] Version info + changelog link in Settings
- **Acceptance**: Help accessible from all screens, email works

---

## Epic: Beta & Release (Dec 30 - Jan 5)

### ISSUE-013: Closed Beta Distribution
- [ ] Build signed AAB: `flutter build appbundle --release`
- [ ] Upload to Play Console Internal Testing track
- [ ] Invite 5-10 Wedding Organizers (collect emails via WA broadcast)
- [ ] Feedback form: Google Form (crash, UX, missing feature, printer model)
- [ ] Triage daily: fix P0 crashes, defer nice-to-haves
- **Acceptance**: ≥5 beta testers active, zero P0 crashes for 48h

### ISSUE-014: Production Release Build
- [ ] Final signed AAB with version `1.0.0+1`
- [ ] Play Console: promote to Production (phased rollout 10% → 100%)
- [ ] Verify: install from Play Store on clean device, first-run wizard works
- [ ] Monitor: crashlytics (if added) / Play Console vitals for 24h
- **Acceptance**: Live on Play Store, installable, no ANR/crash spikes

### ISSUE-015: Launch Landing Page (`hadir.id`)
- [ ] Single-page: hero (tagline + phone mockup), 3 fitur utama, testimoni beta, CTA "Download Play Store"
- [ ] SEO: meta tags, Open Graph, JSON-LD SoftwareApplication schema
- [ ] Analytics: GA4 + Play Store referrer tracking
- [ ] Deploy: GitHub Pages / Cloudflare Pages (free, custom domain)
- **Acceptance**: Page loads <2s, mobile responsive, tracks downloads

---

## Dependencies & Blockers

| Issue | Blocks | Blocked By |
|-------|--------|------------|
| 001 | 002, 003, 011, 015 | — |
| 002 | 003, 011 | 001 |
| 003 | 004, 005, 013 | 001, 002 |
| 004 | 005 | 003 |
| 005 | 007, 013 | 003, 004 |
| 006 | 013 | 003 |
| 007 | 013 | 005 |
| 008 | 013 | — |
| 009 | 013 | — |
| 010 | 013 | 003 |
| 011 | 014 | 001, 002, 015 |
| 012 | 013 | 003 |
| 013 | 014 | 003-012 |
| 014 | — | 013 |
| 015 | 011 | 001 |

---

## Definition of Done (Per Issue)

- [ ] Code merged to `launch-jan` branch
- [ ] `flutter analyze` passes (zero new issues)
- [ ] `flutter test` passes (all existing + new unit/widget tests)
- [ ] Manual QA on physical device (Android 10+)
- [ ] Screenshots/video recorded for reviewer
- [ ] Changelog entry in `CHANGELOG.md`

---

## Quick Start Commands

```bash
# Create branch
git switch -c launch-jan

# After each issue: commit with conventional format
git commit -m "feat(brand): reserve hadir.id domain and package name"

# Run checks before push
flutter analyze && flutter test --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn && dart format --output=none --set-exit-if-changed .

# Build test APK
flutter build apk --release --split-per-abi

# Build AAB for Play Store
flutter build appbundle --release
```

---

**Owner**: @adahra | **Target**: Jan 2-5 Production | **Slack**: #hadir-launch