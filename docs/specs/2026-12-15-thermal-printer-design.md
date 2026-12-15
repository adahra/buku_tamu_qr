# Thermal Printer — Cetak Badge (Design)

**Status:** proposed · **Tanggal:** 2026-12-15 · **App:** Hadir (`id.hadir.app`)
**Menggantikan:** `docs/specs/2026-12-03-launch-jan-issue004-thermal-printer-design.md` (byte-level saja, tidak pernah diimplementasikan)

## Tujuan

Organizer mencetak badge tamu — logo, nama, instansi, nomor meja, QR — ke printer thermal 58 mm / 80 mm, offline, dari layar detail tamu dan badge designer.

## Kondisi awal (fakta kode, 2026-12-15)

- `lib/core/printing/` **tidak ada**. Spec 2026-12-03 hanya dokumen: 0 baris kode, 0 test, `pubspec.yaml` tanpa `esc_pos*`/`image`. Checkbox `[x]` di sana keliru.
- Hardware belum ada di tangan; verifikasi cetak fisik tetap manual.
- `BadgeConfig.logoBase64` sudah ada → renderer tidak perlu baca file, cukup `base64Decode`.
- `GuestRepository.getSetting` / `setSetting` + tabel `AppSettings` sudah ada → tempat simpan pilihan printer dan lebar kertas, **tanpa migrasi schema**.
- `permission_handler ^13.1.1` sudah terpasang; `AndroidManifest.xml` baru punya izin CAMERA.
- `qr_flutter 4.1.0` (`QrPainter.toImageData`) dan `image 4.13.1` (transitif) tersedia.

## Keputusan scope

| Pertanyaan | Keputusan | Alasan |
|---|---|---|
| Transport | **Dua adapter nyata** di belakang satu port: `BluetoothPrinterTransport` (`print_bluetooth_thermal 1.2.5`, publikasi 2026-09-28) dan `SunmiPrinterTransport` (`sunmi_printer_plus 4.2.0`, dukung AGP 9 / Flutter 3.44+) | Printer bawaan Sunmi V2 adalah layanan AIDL, **bukan** Bluetooth; Epson TM-m30 lewat Bluetooth. Satu byte stream, dua transport. |
| Byte builder | `esc_pos_utils_plus 2.0.4` + `image` (deklarasi eksplisit) | Plugin berumur 2 tahun tapi pure Dart (nol permukaan Gradle); hanya untuk emit perintah. QR tetap raster kita sendiri. |
| Cakupan cetak | **Satu badge per tekan** | Batch butuh antrean job untuk nilai yang belum terbukti. |
| Pilihan printer | Layar `/printer`, device + lebar kertas dipersist di `AppSettings` | Tanpa dependency baru, tanpa migrasi. |
| Printer tidak tersedia | Tombol tetap tampil, gagal dengan pesan spesifik | Bisa diuji widget; tidak menyembunyikan kemampuan. |
| Layout | Mengikuti flag `BadgeConfig` (`showLogo`, `showNama`, `showInstansi`, `showNoMeja`, `showQrCode`, `eventName`) | Desain badge sudah jadi sumber kebenaran di `BadgePreview`; cetak tidak boleh punya layout sendiri. |

Ditolak: `esc_pos_bluetooth` (stale sejak 2021, menarik `flutter_bluetooth_basic`), job queue, cetak struk ringkasan, preview cetak baru (sudah ada `BadgePreview`).

## Arsitektur

Ports & adapters di `lib/core/printing/`:

| File | Tanggung jawab | Bergantung pada |
|---|---|---|
| `printer_transport.dart` | `PrinterTransport`, `PrinterDevice`, `PrinterKind`, `PrintResult`, `PrintFailureReason`, `PaperWidth` | — |
| `fake_printer_transport.dart` | Transport in-memory yang merekam byte | interface |
| `sunmi_printer_transport.dart` | Printer bawaan (AIDL) | `sunmi_printer_plus` |
| `bluetooth_printer_transport.dart` | Printer BT paired | `print_bluetooth_thermal`, `permission_handler` |
| `escpos_text.dart` | `sanitizeToAscii`, `truncate`, `wrap` | — |
| `badge_thermal_renderer.dart` | `GuestModel` + `BadgeConfig` + `PaperWidth` → `Uint8List` ESC/POS | `esc_pos_utils_plus`, `qr_flutter`, `image` |
| `print_service.dart` | pilih transport, connect, kirim byte, map error | semua di atas |

### Contracts

```dart
enum PrinterKind { bluetooth, builtin }

class PrinterDevice {
  final String id;      // bluetooth: MAC; builtin: 'sunmi_builtin'
  final String name;    // nama printer untuk UI
  final PrinterKind kind;
  const PrinterDevice({required this.id, required this.name, required this.kind});
}

enum PrintFailureReason {
  permissionDenied, bluetoothOff, noPrinter, connectFailed, writeFailed,
  renderFailed, paperOut,
}

sealed class PrintResult {}

final class PrintSuccess extends PrintResult {
  final int bytesWritten;
  final String printerName;
  const PrintSuccess({required this.bytesWritten, required this.printerName});
}

final class PrintFailure extends PrintResult {
  final PrintFailureReason reason;
  final String message;   // bahasa Indonesia, siap tampil
  const PrintFailure(this.reason, this.message);
}

enum PaperWidth {
  mm58(384),   // 8 dots/mm @203dpi
  mm80(576);
  final int dots;
  const PaperWidth(this.dots);
}

abstract interface class PrinterTransport {
  PrinterKind get kind;
  Future<bool> isAvailable();                    // izin + adapter nyala/printer ada
  Future<List<PrinterDevice>> discover();
  Future<void> connect(PrinterDevice device);
  Future<void> write(Uint8List bytes);
  Future<void> disconnect();
}

class BadgeThermalRenderer {
  Future<Uint8List> render({
    required GuestModel guest,
    required BadgeConfig config,
    PaperWidth paper = PaperWidth.mm58,
    Uint8List? logoBytes,   // override; default: base64Decode(config.logoBase64)
    DateTime? now,          // injeksi waktu → output deterministik
  });
}

class PrintService {
  PrintService({required List<PrinterTransport> transports});

  Future<List<PrinterDevice>> availablePrinters();
  Future<PrintResult> printBadge({
    required GuestModel guest,
    required BadgeConfig config,
    required PrinterDevice device,
    required PaperWidth paper,
  });
}
```

**Boundary 1** — renderer menerima byte logo, bukan path. Nol `dart:io`, jalan di `flutter test` biasa.
**Boundary 2** — `PrintService` tidak membaca Riverpod; UI me-resolve provider dan mengoper nilai.
**Boundary 3** — transport tidak tahu soal badge/layout; hanya byte. Renderer tidak tahu transport.

## Izin & deteksi

- `AndroidManifest.xml` tambah:
  - `<uses-permission android:name="android.permission.BLUETOOTH" android:maxSdkVersion="30" />`
  - `<uses-permission android:name="android.permission.BLUETOOTH_ADMIN" android:maxSdkVersion="30" />`
  - `<uses-permission android:name="android.permission.BLUETOOTH_CONNECT" />`
  - `<uses-permission android:name="android.permission.BLUETOOTH_SCAN" />`
- Android 12+ (`SDK_INT >= 31`): `Permission.bluetoothConnect` + `Permission.bluetoothScan` lewat `permission_handler`; ditolak → `PrintFailureReason.permissionDenied` tanpa memanggil plugin.
- `resolveTransports()`: `[SunmiPrinterTransport(), BluetoothPrinterTransport()]`, urut. `availablePrinters()` menjalankan `discover()` tiap transport yang `isAvailable() == true` dan menggabungkan hasil; Sunmi menghasilkan satu entri `builtin` bila `getStatus()` tidak `null` dan tidak melempar.
- Android 11 ke bawah: `pairedBluetooths` cukup; tidak ada runtime permission tambahan.

## Persistensi (tanpa migrasi)

| Key `AppSettings` | Nilai |
|---|---|
| `printer_device` | JSON `{"id":"...","name":"...","kind":"bluetooth"\|"builtin"}` |
| `printer_paper` | `"mm58"` \| `"mm80"` (default `mm58`) |

Dibaca `printerSettingsProvider` (FutureProvider) → `printerDeviceProvider` / `paperWidthProvider` (StateProvider yang di-seed dari setting). Restore backup ikut membawa dua key ini karena settings di-restore apa adanya.

## Data flow

```
GuestDetailScreen ikon "Cetak badge"
  → ref.read(printServiceProvider)
  → device = printerDeviceProvider (dari AppSettings)
  → PrintService.printBadge(guest, badgeConfig, device, paper)
      1. transport = transports.firstWhere(kind == device.kind)
      2. isAvailable()? tidak → PrintFailure(noPrinter | permissionDenied | bluetoothOff)
      3. render bytes           gagal → PrintFailure(renderFailed)
      4. connect → write → disconnect
  → snackbar hijau "Badge terkirim ke printer" / merah reason.message
```

## Byte pipeline

Satuan: 203 dpi → **8 dots/mm**; `mm58` = 384 dots, `mm80` = 576 dots. Matematika layout integer dots.

**QR** — isi QR = `guest.qrPayload` verbatim (JSON plain `QrPayload.toJson()`, dipakai dedup & `BadgePreview`). Round-trip tetap terdeteksi duplikat.

**Blok slip** (58 mm; ×1.5 untuk 80 mm):

| Blok | Aturan |
|---|---|
| Feed | 2 baris |
| Logo | hanya bila `config.showLogo && logoBytes != null`; fit ≤ 288×96 dots, center |
| `eventName` | font A, center, 1 baris, potong 32 char |
| Divider | `-` selebar area cetak |
| `nama` | 2×2, center, wrap ≤ 2 baris lalu `...` |
| `instansi` | font A, 1 baris, potong (bila `showInstansi`) |
| `noMeja` | `Meja: X`, bold (bila `showNoMeja`) |
| QR | raster, center (bila `showQrCode`) |
| Timestamp | font B, `dd MMM yyyy HH:mm`, locale `id_ID` |
| Tail | feed 3 + `cut()` |

**Ukuran QR.** ECC M; jumlah modul termasuk quiet zone 4 modul. Ambil skala integer terbesar `s` dengan `modul × s ≤ maxQrDots` (288 / 480), target `s ≥ 3`, floor 2. Bila `s = 2` masih meluap → ulang sekali dengan ECC L; masih meluap → `throw` (`renderFailed`). QR tidak pernah dipotong diam-diam.

**Bitmap.** `QrPainter.toImageData(size)` → `img.decodePng` → `img.copyResize` ke target dots → `Generator.imageRaster(align: center)`.

**Non-ASCII.** CP437 mengacaukan `Café`/kurung kurap. `sanitizeToAscii()` memetakan aksen umum dan smart quotes; sisanya `?` + `debugPrint`. Penanda potong selalu `'...'`, bukan `'…'`. Data QR biner, tidak disentuh.

**Determinisme.** `render()` fungsi murni dari `(guest, config, paper, now, logoBytes)`; `DateTime.now()` tidak pernah dipanggil di dalam.

**Pemetaan error.** Renderer throw → `renderFailed`. `connect` throw → `connectFailed`. `write` throw → `writeFailed`. Tidak ada transport/`discover()` kosong → `noPrinter`. Status printer `paperOut` (bila adapter melaporkannya) → `paperOut`.

**Seleksi device.** `PrintService` **tidak** memilih sendiri: device datang dari settings. Bila device tersimpan tidak muncul saat `discover()`, UI menampilkan picker ulang (bukan diam-diam pindah printer).

## UI

Provider baru di `core/providers.dart`:

```dart
final printerTransportsProvider = Provider<List<PrinterTransport>>(
  (ref) => [SunmiPrinterTransport(), BluetoothPrinterTransport()],
);
final printServiceProvider = Provider<PrintService>(
  (ref) => PrintService(transports: ref.watch(printerTransportsProvider)),
);
final printerDeviceProvider = StateProvider<PrinterDevice?>((ref) => null);
final paperWidthProvider = StateProvider<PaperWidth>((ref) => PaperWidth.mm58);
```

**Layar `/printer` (`PrinterSettingsScreen`)** — route baru di `app_router.dart`, masuk `MoreScreen` section "Perangkat":
- status adapter (`isAvailable`, pesan bila izin/Bluetooth mati) + tombol "Minta izin" bila `permissionDenied`
- daftar printer dari `availablePrinters()` (nama + jenis), pilih satu → simpan `printer_device`
- pilihan lebar kertas 58/80 → simpan `printer_paper`
- tombol "Cetak Halaman Uji" → badge contoh hardcoded

**`GuestDetailScreen`** jadi `ConsumerStatefulWidget`: ikon print di AppBar, `tooltip: 'Cetak badge'`, diganti `CircularProgressIndicator` 18px selama proses; `if (!mounted) return;` setelah tiap `await`.

**`BadgeDesignerScreen`** tambah tombol "Test Cetak" memakai guest contoh (`BadgeDesignerScreen` line ~485) + config aktif.

String UI baru masuk `AppStrings` (AGENTS.md: jangan hardcode string berulang): `printBadge`, `printSuccess`, `printNoPrinter`, `printPermissionDenied`, `printBluetoothOff`, `printerSettingsTitle`, `paperWidthLabel`, `testPrint`.

## Tests

`test/printing/escpos_text_test.dart`
- `'Café' → 'Cafe'`, `'“Halo”' → '"Halo"'`, `'日本' → '??'`
- `truncate` menambahkan `'...'` dan tidak pernah melampaui lebar dots

`test/printing/badge_thermal_renderer_test.dart`
- output mulai init `1B 40`, berakhir cut `1D 56 …`
- deterministik: input sama → byte identik, dua kali
- tabel skala QR: `(45,288)→6`, `(57,288)→5`, `(77,288)→3`, `(97,288)→2`, `(153,288)→null`
- `nama` panjang: wrap 2 baris lalu `...`
- 58 mm vs 80 mm: keduanya memuat header raster `GS v 0`, stream berbeda
- `logoBytes` null vs PNG 4×4: jalur PNG lebih panjang, ada blok raster ekstra
- `instansi`/`noMeja` null → tidak crash, output lebih pendek
- `id` 4000 char → throw setelah retry ECC L
- flag `showQrCode: false` → tidak ada blok raster QR

`test/printing/print_service_test.dart` (fake transport)
- tidak tersedia → `PrintFailure(noPrinter)`, `write` tidak dipanggil
- tersedia → `PrintSuccess`, `bytesWritten == bytes.length`, byte terekam
- `write` throw → `writeFailed`; renderer throw → `renderFailed`
- device tersimpan hilang dari `discover()` → `noPrinter`

`test/printing/guest_detail_print_test.dart` (widget, `ProviderScope` override)
- tap ikon → snackbar sesuai hasil; ikon nonaktif selama proses

`test/printing/printer_settings_screen_test.dart` (widget, fake transport)
- daftar printer tampil, pilih → `AppSettings` berisi `printer_device`
- pilih 80 mm → `printer_paper == 'mm80'`

## Dependencies

```yaml
esc_pos_utils_plus: 2.0.4   # pin, pure Dart
print_bluetooth_thermal: ^1.2.5
sunmi_printer_plus: ^4.2.0
image: ^4.13.1              # eksplisit (kini transitif via pdf/qr_flutter)
```

## Non-goals

Batch print, struk ringkasan, print queue/retry otomatis, preview cetak baru, cetak via USB/network/IP, layout badge khusus thermal (layout = `BadgeConfig`), i18n.

## Acceptance

- [ ] `flutter analyze --fatal-infos` bersih, `flutter test` hijau (151 + test baru), `dart format` clean
- [ ] `flutter build apk --debug` hijau dengan 4 dependency baru
- [ ] Renderer: byte stream deterministik, QR raster, tabel skala teruji
- [ ] `PrintService` teruji penuh lewat fake transport (7 kasus error/sukses)
- [ ] Tombol "Cetak badge" di `GuestDetailScreen` + "Test Cetak" di `BadgeDesignerScreen`
- [ ] Layar `/printer`: pilih printer + lebar kertas, persist di `AppSettings`
- [ ] Izin Bluetooth dipinta sesuai versi Android, penolakan → pesan jelas
- [ ] **Manual (butuh hardware):** badge tercetak di 58 mm dan 80 mm, QR terbaca scanner aplikasi ini

## Risks

- `esc_pos_utils_plus` 2.0.4 tidak dirawat. Mitigasi: pure Dart, dipin, hanya emit perintah, QR raster milik sendiri.
- `sunmi_printer_plus` hanya Android dan hanya device Sunmi. Mitigasi: di belakang port; `isAvailable()` false di device lain.
- `print_bluetooth_thermal` memakai `BLUETOOTH_SCAN` untuk daftar paired di sebagian ROM. Mitigasi: izin dipinta eksplisit, kegagalan izin jadi pesan, bukan crash.
- Tanpa hardware, kebenaran byte hanya diuji struktural (header, ukuran, urutan). Spasi/densitas bisa masih perlu koreksi setelah cetak pertama — itu kerja verifikasi manual, bukan redesign.