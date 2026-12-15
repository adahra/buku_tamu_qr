# Thermal Printer (Cetak Badge) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:subagent-driven-development atau superpowers:executing-plans. Langkah memakai checkbox (`- [ ]`).

**Goal:** Organizer mencetak badge tamu (logo, nama, instansi, no meja, QR) ke printer thermal 58/80 mm lewat Bluetooth atau printer bawaan Sunmi, offline.

**Architecture:** Ports & adapters di `lib/core/printing/`: satu interface `PrinterTransport` dengan dua adapter nyata (`print_bluetooth_thermal`, `sunmi_printer_plus`) + fake untuk test. Renderer pure Dart menghasilkan ESC/POS dari `GuestModel` + `BadgeConfig`. `PrintService` merangkai transport + renderer. Pilihan printer/lebar kertas disimpan di `AppSettings` yang sudah ada (satu sumber kebenaran: DB).

**Tech Stack:** Flutter 3.47, Dart 3.13, Riverpod 3, Drift (`AppSettings`), `esc_pos_utils_plus`, `image`, `qr_flutter`, `permission_handler`, `print_bluetooth_thermal`, `sunmi_printer_plus`.

**Spec:** `docs/specs/2026-12-15-thermal-printer-design.md`

## Global Constraints

- Tanpa perubahan schema Drift; tanpa `SharedPreferences`.
- Renderer nol `dart:io`, nol akses provider, nol `DateTime.now()` di dalam `render()`.
- Transport tidak boleh tahu layout badge; renderer tidak boleh tahu transport.
- Test tidak boleh menyentuh plugin native: selalu lewat `FakePrinterTransport`.
- QR tidak pernah dipotong; meluap → `throw`.
- Verifikasi sebelum klaim selesai: `dart format --set-exit-if-changed .`, `flutter analyze --fatal-infos`, `flutter test --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn`, `flutter build apk --debug`.

## Review Focus

- Byte stream deterministik dan berurutan (init → blok → cut).
- Isi QR = `guest.qrPayload` verbatim; jangan re-encode.
- `availability()` harus membedakan permissionDenied / bluetoothOff / noPrinter; tidak boleh ada jalur gagal yang jadi sukses senyap.
- `disconnect()` jalan walau `write` throw.
- `AppSettings` dibaca/ditulis lewat repository, bukan SQL langsung dari UI; setting rusak tidak boleh crash.

---

### Task 1: Dependencies + izin manifest
**Review:** per-task — perubahan Gradle/manifest
**Files:** `pubspec.yaml`, `android/app/src/main/AndroidManifest.xml`
**Interfaces:** menyediakan `esc_pos_utils_plus`, `image`, `print_bluetooth_thermal`, `sunmi_printer_plus`.

- [ ] Step 1: tambah 4 dependency (versi di spec §Dependencies), `flutter pub get`.
- [ ] Step 2: tambah 4 `uses-permission` Bluetooth di manifest (`BLUETOOTH`/`BLUETOOTH_ADMIN` dengan `maxSdkVersion="30"`, `BLUETOOTH_CONNECT`, `BLUETOOTH_SCAN`).
- [ ] Step 3: `flutter build apk --debug` → harus hijau sebelum lanjut (bukti plugin tidak merusak Gradle/AGP 9).

### Task 2: Kontrak transport + hasil cetak
**Review:** per-task — kontrak publik
**Files:** Create `lib/core/printing/printer_transport.dart`; Test `test/printing/contract_test.dart`
**Interfaces (produces):** `PrinterKind`, `PrinterDevice`, `PrintAvailability`/`PrinterReady`/`PrinterUnavailable`, `PrinterTransport`, `PrintResult`/`PrintSuccess`/`PrintFailure`, `PrintFailureReason`, `PaperWidth`.

- [ ] Step 1: test gagal — `PaperWidth.mm58.dots == 384`, `mm80.dots == 576`; `PrintFailure` membawa `reason` + `message` non-kosong.
- [ ] Step 2: jalankan test, harap gagal.
- [ ] Step 3: implementasi file kontrak (tanpa dependency plugin).
- [ ] Step 4: test hijau; `flutter analyze` bersih.

### Task 3: Fake transport
**Review:** skip (test-only)
**Files:** Create `lib/core/printing/fake_printer_transport.dart`; Test `test/printing/fake_transport_test.dart`
**Interfaces (produces):** `FakePrinterTransport({availability, devices, failOnConnect, failOnWrite})`, getter `writes` (`List<Uint8List>`), `connectCount`, `disconnectCount`.

- [ ] Step 1: test gagal — rekam byte, hitung connect/disconnect, bisa disetel throw di `connect`/`write`, bisa disetel `PrinterUnavailable`.
- [ ] Step 2: implementasi; test hijau.

### Task 4: Sanitizer & pemotong teks ESC/POS
**Review:** per-task — logika encoding
**Files:** Create `lib/core/printing/escpos_text.dart`; Test `test/printing/escpos_text_test.dart`
**Interfaces (produces):** `String sanitizeToAscii(String)`, `String truncateDots(String, int widthDots, {int fontDotsPerChar})`, `List<String> wrapLines(String, int widthDots, {int maxLines})`.

- [ ] Step 1: test gagal — `'Café'→'Cafe'`, `'“Halo”'→'"Halo"'`, `'日本'→'??'`; `truncateDots` menambahkan `'...'` dan tidak melampaui lebar; `wrapLines(maxLines: 2)` maksimal 2 baris.
- [ ] Step 2: implementasi (font A ≈ 12 dots/char, font B ≈ 9 — konstanta di file ini).
- [ ] Step 3: test hijau.

### Task 5: Badge thermal renderer
**Review:** per-task — inti byte stream
**Files:** Create `lib/core/printing/badge_thermal_renderer.dart`; Test `test/printing/badge_thermal_renderer_test.dart`
**Interfaces (produces):** `BadgeThermalRenderer.render({guest, config, paper, logoBytes, now}) → Future<Uint8List>`; `static int? qrScale(int modules, int maxDots)`.

- [ ] Step 1: test gagal — init/cut, determinisme, tabel skala `(45,288)→6 (57,288)→5 (77,288)→3 (97,288)→2 (153,288)→null (57,480)→8 (79,480)→6`, wrap nama, 58 vs 80 berbeda, logo null vs PNG, logo base64 rusak → tetap jalan, field null, flag `showQrCode:false`, `id` 4000 char → throw.
- [ ] Step 2: implementasi blok sesuai spec §Byte pipeline (urutan = tabel spec).
- [ ] Step 3: test hijau. Data QR nyata (bukan payload palsu) supaya raster benar-benar dihasilkan `QrPainter`.

### Task 6: Transport Sunmi (printer bawaan)
**Review:** per-task — kode platform
**Files:** Create `lib/core/printing/sunmi_printer_transport.dart`
**Interfaces (produces):** `SunmiPrinterTransport implements PrinterTransport` (`kind == builtin`); `discover()` → satu `PrinterDevice(id: 'sunmi_builtin', name: 'Printer bawaan (Sunmi)')` bila `getStatus()` tersedia.

- [ ] Step 1: implementasi — `availability()`: izin tidak relevan; `getStatus()` `null`/throw → `PrinterUnavailable(noPrinter, …)`, selain itu `PrinterReady`.
- [ ] Step 2: `write` = `printEscPos(bytes.toList())`; `connect`/`disconnect` no-op.
- [ ] Step 3: `flutter analyze` bersih; tidak ada unit test (plugin native) — cakupan lewat build + manual.

### Task 7: Transport Bluetooth
**Review:** per-task — kode platform + izin
**Files:** Create `lib/core/printing/bluetooth_printer_transport.dart`
**Interfaces (produces):** `BluetoothPrinterTransport implements PrinterTransport` (`kind == bluetooth`); `discover()` memetakan `pairedBluetooths` → `PrinterDevice(id: macAdress, name: name)`.

- [ ] Step 1: implementasi `availability()` urut: Android 12+ → `isPermissionBluetoothGranted`; `bluetoothEnabled`; selain itu `PrinterReady` (dengan pesan berbeda untuk tiap kasus).
- [ ] Step 2: `connect` = `connect(macPrinterAddress: device.id)`; `write` = `writeBytes(bytes)`; `disconnect` = `PrintBluetoothThermal.disconnect`.
- [ ] Step 3: `flutter analyze` bersih; build tetap hijau.

### Task 8: PrintService
**Review:** per-task — orkestrasi + pemetaan error
**Files:** Create `lib/core/printing/print_service.dart`; Test `test/printing/print_service_test.dart`
**Interfaces (produces):** `PrintService({required List<PrinterTransport> transports})`, `availablePrinters()`, `printBadge({guest, config, device, paper})`.

- [ ] Step 1: test gagal (fake transport) — `PrinterUnavailable(permissionDenied)` lewat tanpa memanggil `write`; kind tidak cocok → noPrinter; sukses → `PrintSuccess` dengan `bytesWritten == bytes.length`; `connect`/`write`/renderer throw → reason sesuai; `disconnect` tetap dipanggil saat `write` throw; device hilang dari `discover()` → noPrinter.
- [ ] Step 2: implementasi; `disconnect()` di `finally`, kegagalannya diabaikan.
- [ ] Step 3: test hijau.

### Task 9: Provider + persistence
**Review:** per-task — state
**Files:** Modify `lib/core/providers.dart`; Test tambahan di `test/providers_test.dart`
**Interfaces (produces):** `printerTransportsProvider`, `printServiceProvider`, `printerSettingsProvider` (FutureProvider<({PrinterDevice? device, PaperWidth paper})>), `printerDevicesProvider`.

- [ ] Step 1: test gagal — setting kosong → `device == null`, `paper == mm58`; JSON `printer_device` rusak → `device == null` tanpa throw; `printer_paper == 'mm80'` → `PaperWidth.mm80`.
- [ ] Step 2: tambah provider + `parsePrinterDevice` / `parsePaperWidth` (pure, teruji).
- [ ] Step 3: test hijau.

### Task 10: Layar Pengaturan Printer
**Review:** per-task — UI + persistence
**Files:** Create `lib/presentation/screens/printer_settings_screen.dart`; Modify `lib/core/router/app_router.dart` (`/printer`), `lib/presentation/screens/more_screen.dart` (section "Perangkat"), `lib/core/constants/app_strings.dart`; Test `test/printing/printer_settings_screen_test.dart`

- [ ] Step 1: test gagal (fake transport via override) — daftar printer tampil; pilih printer → `AppSettings.printer_device` terisi; pilih 80 mm → `printer_paper == 'mm80'`; `PrinterUnavailable(permissionDenied)` → tombol "Minta izin" muncul; "Cetak Halaman Uji" memanggil `printBadge` sekali.
- [ ] Step 2: implementasi layar + route + entri menu.
- [ ] Step 3: test hijau.

### Task 11: Tombol cetak di detail tamu & badge designer
**Review:** per-task — UI
**Files:** Modify `lib/presentation/screens/guest_detail_screen.dart` (jadi `ConsumerStatefulWidget`), `lib/presentation/screens/badge_designer_screen.dart`, `lib/presentation/widgets/badge_preview.dart` (ekstrak `static GuestModel sampleGuest()` dari `badge_preview_section.dart:37`); Test `test/printing/guest_detail_print_test.dart`

- [ ] Step 1: test gagal — tap ikon → `printBadge` dipanggil dengan guest + config aktif; snackbar sukses/gagal sesuai `PrintResult`; ikon nonaktif selama proses; `printer_device` belum diisi → tidak memanggil service, arahkan ke `/printer`.
- [ ] Step 2: implementasi tombol + guard `_isPrinting` + `if (!mounted) return;` setelah tiap `await`.
- [ ] Step 3: `BadgeDesignerScreen` pakai `BadgePreview.sampleGuest()` untuk "Test Cetak" (dan `badge_preview_section.dart` memakai fungsi yang sama, bukan literal duplikat).
- [ ] Step 4: test hijau.

### Task 12: Verifikasi penuh
- [ ] `dart format --set-exit-if-changed .`
- [ ] `flutter analyze --fatal-infos`
- [ ] `flutter test --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn`
- [ ] `flutter build apk --debug`
- [ ] Perbarui `AUDIT_FLUTTER.md` (thermal printer: ✗ → terimplementasi, sisa verifikasi hardware) dan `LAUNCH_ISSUES.md` ISSUE-004.

## Manual verification (butuh hardware, tidak bisa otomatis)

- [ ] Pasangkan Epson TM-m30 di Android → muncul di daftar printer → cetak 58 mm dan 80 mm.
- [ ] Sunmi V2: `Printer bawaan (Sunmi)` muncul tanpa pairing → cetak badge.
- [ ] QR hasil cetak dipindai `ScanScreen` aplikasi ini → tamu terdeteksi duplikat (payload identik).
- [ ] Teks aksen (`Café`) tercetak benar atau `Cafe`, tanpa karakter sampah.
- [ ] Kertas habis / printer mati di tengah → snackbar error, aplikasi tetap responsif.