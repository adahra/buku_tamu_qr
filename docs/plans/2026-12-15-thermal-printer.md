# Thermal Printer (Cetak Badge) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:subagent-driven-development atau superpowers:executing-plans. Langkah memakai checkbox (`- [ ]`).

**Goal:** Organizer mencetak badge tamu (logo, nama, instansi, no meja, QR) ke printer thermal 58/80 mm lewat Bluetooth atau printer bawaan Sunmi, offline.

**Architecture:** Ports & adapters di `lib/core/printing/`: satu interface `PrinterTransport` dengan dua adapter nyata (`print_bluetooth_thermal`, `sunmi_printer_plus`) + fake untuk test. Renderer pure Dart menghasilkan ESC/POS dari `GuestModel` + `BadgeConfig`. `PrintService` hanya merangkai transport + renderer. Pilihan printer/lebar kertas disimpan di tabel `AppSettings` yang sudah ada.

**Tech Stack:** Flutter 3.47, Dart 3.13, Riverpod 3, Drift (`AppSettings`), `esc_pos_utils_plus`, `image`, `qr_flutter`, `permission_handler`, `print_bluetooth_thermal`, `sunmi_printer_plus`.

**Spec:** `docs/specs/2026-12-15-thermal-printer-design.md`

## Global Constraints

- Tanpa perubahan schema Drift; tanpa `SharedPreferences`.
- Renderer nol `dart:io`, nol akses provider, nol `DateTime.now()` di dalam `render()`.
- Transport tidak boleh tahu layout badge; renderer tidak boleh tahu transport.
- Test tidak boleh menyentuh plugin native: selalu lewat `FakePrinterTransport` / injeksi.
- QR tidak pernah dipotong; meluap → `throw`.
- Perintah verifikasi lengkap sebelum klaim selesai: `dart format --set-exit-if-changed .`, `flutter analyze --fatal-infos`, `flutter test --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn`, `flutter build apk --debug`.

## Review Focus

- Byte stream deterministik dan berurutan (init → blok → cut).
- Isi QR = `guest.qrPayload` verbatim; jangan re-encode.
- Error transport tidak boleh berubah jadi sukses senyap; setiap kegagalan punya `reason` + pesan Indonesia.
- Izin Bluetooth: penolakan tidak boleh membuat crash atau dialog berulang.
- `AppSettings` key dibaca/ditulis lewat repository, bukan SQL langsung dari UI.

---

### Task 1: Dependencies + izin manifest
**Review:** per-task — perubahan Gradle/manifest
**Files:** `pubspec.yaml`, `android/app/src/main/AndroidManifest.xml`
**Interfaces:** menyediakan `esc_pos_utils_plus`, `image`, `print_bluetooth_thermal`, `sunmi_printer_plus`.

- [ ] Step 1: tambah 4 dependency (versi di spec §Dependencies), `flutter pub get`.
- [ ] Step 2: tambah 4 `uses-permission` Bluetooth di manifest (`BLUETOOTH`/`BLUETOOTH_ADMIN` dengan `maxSdkVersion="30"`, `BLUETOOTH_CONNECT`, `BLUETOOTH_SCAN`).
- [ ] Step 3: `flutter build apk --debug` → harus hijau sebelum lanjut (bukti plugin tidak merusak Gradle).

### Task 2: Kontrak transport + hasil cetak
**Review:** per-task — kontrak publik
**Files:** Create `lib/core/printing/printer_transport.dart`; Test `test/printing/print_contract_test.dart`
**Interfaces (produces):** `PrinterKind`, `PrinterDevice`, `PrinterTransport`, `PrintResult`/`PrintSuccess`/`PrintFailure`, `PrintFailureReason`, `PaperWidth`.

- [ ] Step 1: test gagal — `PaperWidth.mm58.dots == 384`, `mm80.dots == 576`; `PrintFailure` membawa `reason` + `message` non-kosong.
- [ ] Step 2: jalankan test, harap gagal.
- [ ] Step 3: implementasi file kontrak (tanpa dependency plugin).
- [ ] Step 4: test hijau; `flutter analyze` bersih.

### Task 3: Fake transport
**Review:** skip (test-only)
**Files:** Create `lib/core/printing/fake_printer_transport.dart`; Test `test/printing/fake_transport_test.dart`
**Interfaces (produces):** `FakePrinterTransport({available, devices, failOnConnect, failOnWrite, paperOut})`, getter `writes` (`List<Uint8List>`), `connectCount`.

- [ ] Step 1: test gagal — rekam byte, hitung connect, bisa disetel throw di `connect`/`write`.
- [ ] Step 2: implementasi; test hijau.

### Task 4: Sanitizer teks ESC/POS
**Review:** per-task — logika encoding
**Files:** Create `lib/core/printing/escpos_text.dart`; Test `test/printing/escpos_text_test.dart`
**Interfaces (produces):** `String sanitizeToAscii(String)`, `String truncateDots(String, int width, {int maxLines})`.

- [ ] Step 1: test gagal — `'Café'→'Cafe'`, `'“Halo”'→'"Halo"'`, `'日本'→'??'`; `truncateDots` menambahkan `'...'` dan tidak melampaui lebar.
- [ ] Step 2: implementasi (font A ≈ 12 dots/char, font B ≈ 9 — konstanta di file ini).
- [ ] Step 3: test hijau.

### Task 5: Badge thermal renderer
**Review:** per-task — inti byte stream
**Files:** Create `lib/core/printing/badge_thermal_renderer.dart`; Test `test/printing/badge_thermal_renderer_test.dart`
**Interfaces (produces):** `BadgeThermalRenderer.render({guest, config, paper, logoBytes, now}) → Future<Uint8List>`; `static int? qrScale(int modules, int maxDots)`.

- [ ] Step 1: test gagal — init/cut, determinisme, tabel skala `(45,288)→6 (57,288)→5 (77,288)→3 (97,288)→2 (153,288)→null`, wrap nama, 58 vs 80 berbeda, logo null vs PNG, field null, flag `showQrCode:false`, `id` 4000 char → throw.
- [ ] Step 2: implementasi blok sesuai spec §Byte pipeline (urutan blok = tabel spec).
- [ ] Step 3: test hijau. Semua test memakai data QR nyata (bukan payload palsu) supaya raster dihasilkan `QrPainter`.

### Task 6: Transport Sunmi (printer bawaan)
**Review:** per-task — kode platform
**Files:** Create `lib/core/printing/sunmi_printer_transport.dart`
**Interfaces (produces):** `SunmiPrinterTransport implements PrinterTransport` (`kind == PrinterKind.builtin`); `discover()` → satu `PrinterDevice(id: 'sunmi_builtin', name: 'Printer bawaan (Sunmi)')` bila `getStatus()` tersedia.

- [ ] Step 1: implementasi: `isAvailable()` = `getStatus()` tidak null/tidak throw; `write` = `printEscPos(bytes.toList())`; `connect`/`disconnect` no-op.
- [ ] Step 2: `flutter analyze` bersih; tidak ada test unit (plugin native) — cakupannya lewat build + manual.

### Task 7: Transport Bluetooth
**Review:** per-task — kode platform + izin
**Files:** Create `lib/core/printing/bluetooth_printer_transport.dart`
**Interfaces (produces):** `BluetoothPrinterTransport implements PrinterTransport` (`kind == bluetooth`); `discover()` memetakan `pairedBluetooths` → `PrinterDevice(id: macAdress, name: name)`.

- [ ] Step 1: implementasi: `isAvailable()` = izin Android 12+ (`isPermissionBluetoothGranted`) **dan** `bluetoothEnabled`; `connect` = `connect(macPrinterAddress: device.id)`; `write` = `writeBytes(bytes)`; `disconnect` = `PrintBluetoothThermal.disconnect`.
- [ ] Step 2: `flutter analyze` bersih; build tetap hijau.

### Task 8: PrintService
**Review:** per-task — orkestrasi + pemetaan error
**Files:** Create `lib/core/printing/print_service.dart`; Test `test/printing/print_service_test.dart`
**Interfaces (produces):** `PrintService({required List<PrinterTransport> transports})`, `availablePrinters()`, `printBadge({guest, config, device, paper})`.

- [ ] Step 1: test gagal (fake transport) — noPrinter/izin/connectFailed/writeFailed/renderFailed/sukses + `bytesWritten`, device hilang dari `discover()` → `noPrinter`.
- [ ] Step 2: implementasi; map tiap throw ke `PrintFailureReason` sesuai spec, `disconnect()` selalu di `finally`.
- [ ] Step 3: test hijau.

### Task 9: Provider + wiring persistence
**Review:** per-task — state
**Files:** Modify `lib/core/providers.dart`
**Interfaces (produces):** `printerTransportsProvider`, `printServiceProvider`, `printerDeviceProvider`, `paperWidthProvider`, `printerSettingsProvider`.

- [ ] Step 1: tambah provider sesuai spec §UI.
- [ ] Step 2: `printerSettingsProvider` membaca `printer_device` + `printer_paper` dari `guestRepositoryProvider.getSetting`, mem-parse JSON dengan fallback `null`/`mm58` (input rusak tidak boleh crash).
- [ ] Step 3: test provider di `test/providers_test.dart` — setting kosong → default; JSON rusak → `null` tanpa throw.

### Task 10: Layar Pengaturan Printer
**Review:** per-task — UI + persistence
**Files:** Create `lib/presentation/screens/printer_settings_screen.dart`; Modify `lib/core/router/app_router.dart` (`/printer`), `lib/presentation/screens/more_screen.dart` (section "Perangkat"), `lib/core/constants/app_strings.dart`; Test `test/printing/printer_settings_screen_test.dart`

- [ ] Step 1: test gagal (fake transport via override) — daftar printer tampil; pilih printer → `AppSettings.printer_device` terisi; pilih 80 mm → `printer_paper == 'mm80'`; tombol "Cetak Halaman Uji" memanggil `printBadge` sekali.
- [ ] Step 2: implementasi layar + route + entri menu.
- [ ] Step 3: test hijau.

### Task 11: Tombol cetak di detail tamu & badge designer
**Review:** per-task — UI
**Files:** Modify `lib/presentation/screens/guest_detail_screen.dart` (jadi `ConsumerStatefulWidget`), `lib/presentation/screens/badge_designer_screen.dart`; Test `test/printing/guest_detail_print_test.dart`

- [ ] Step 1: test gagal — tap ikon → `PrintService.printBadge` dipanggil dengan guest+config aktif; snackbar sukses/gagal sesuai `PrintResult`; ikon nonaktif selama proses; device tanpa setting → arahkan ke `/printer`.
- [ ] Step 2: implementasi tombol + guard `_isPrinting` + `if (!mounted) return;`.
- [ ] Step 3: test hijau.

### Task 12: Verifikasi penuh
- [ ] `dart format --set-exit-if-changed .`
- [ ] `flutter analyze --fatal-infos`
- [ ] `flutter test --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn`
- [ ] `flutter build apk --debug`
- [ ] Perbarui `AUDIT_FLUTTER.md` (thermal printer: dari ✗ jadi terimplementasi + sisa verifikasi hardware) dan `LAUNCH_ISSUES.md` ISSUE-004.

## Manual verification (butuh hardware, tidak bisa otomatis)

- [ ] Pasangkan Epson TM-m30 di Android → muncul di daftar printer → cetak 58 mm dan 80 mm.
- [ ] Sunmi V2: `Printer bawaan (Sunmi)` muncul tanpa pairing → cetak badge.
- [ ] QR hasil cetak dipindai oleh `ScanScreen` aplikasi ini → tamu terdeteksi sebagai duplikat (payload identik).
- [ ] Teks aksen (`Café`) tercetak benar atau `Cafe`, tidak ada karakter sampah.
- [ ] Kertas habis / printer mati di tengah → snackbar error, aplikasi tetap responsif.