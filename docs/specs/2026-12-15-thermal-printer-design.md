# Thermal Printer — Cetak Badge (Design)

**Status:** proposed (revisi 2, setelah review terhadap kode) · **Tanggal:** 2026-12-15 · **App:** Hadir (`id.hadir.app`)
**Menggantikan:** `docs/specs/2026-12-03-launch-jan-issue004-thermal-printer-design.md` (byte-level saja, tidak pernah diimplementasikan)

## Tujuan

Organizer mencetak badge tamu — logo, nama, instansi, nomor meja, QR — ke printer thermal 58 mm / 80 mm, offline, dari layar detail tamu dan badge designer.

## Kondisi awal (fakta kode, diverifikasi 2026-12-15)

- `lib/core/printing/` **tidak ada**. Spec 2026-12-03 hanya dokumen: 0 baris kode, 0 test, `pubspec.yaml` tanpa `esc_pos*`. Checkbox `[x]` di sana keliru.
- **Nol device** (dikonfirmasi operator, 2026-12-15). Keputusan: hanya adapter Bluetooth yang dikirim; adapter Sunmi ditunda ke 004b sampai ada unitnya.
- `BadgeConfig.logoBase64` sudah ada → renderer tidak baca file, cukup `base64Decode`.
- `GuestRepository.getSetting` / `setSetting` + tabel `AppSettings` sudah ada → tempat simpan pilihan printer dan lebar kertas, **tanpa migrasi schema**.
- `permission_handler 13.1.1` terpasang; `AndroidManifest.xml` hanya punya izin CAMERA.
- `qr_flutter 4.1.0`: `QrPainter.toImageData(double size, {format: png})` ada (`qr_painter.dart:485`).
- `image 4.13.1` transitif (via `pdf`); `esc_pos_utils_plus` dan `print_bluetooth_thermal` sama-sama minta `image ^4.0.17` → **tidak ada konflik versi** (diverifikasi dari pub.dev API).
- Guest contoh untuk preview ada inline di `badge_preview_section.dart:37-44` (bukan `BadgeDesignerScreen`, file itu 255 baris). Diekstrak jadi `BadgePreview.sampleGuest()` di Task 10.

## Keputusan scope

| Pertanyaan | Keputusan | Alasan |
|---|---|---|
| Transport | **Satu adapter nyata** sekarang: `BluetoothPrinterTransport` (`print_bluetooth_thermal 1.2.5`, publikasi 2026-09-28). `SunmiPrinterTransport` (AIDL) ditunda ke 004b | Bluetooth mencakup Epson TM-m30 dan mayoritas printer 58/80 mm. Adapter Sunmi hanya berguna di unit Sunmi yang belum ada, dan menambah permukaan Gradle yang sedang sensitif (AGP 9 + Flutter 3.47). Port sudah menyediakan `PrinterKind.builtin`, jadi 004b tidak mengubah kontrak. |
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
| `printer_transport.dart` | `PrinterTransport`, `PrinterDevice`, `PrinterKind`, `PrintAvailability`, `PrintResult`, `PrintFailureReason`, `PaperWidth` | — |
| `fake_printer_transport.dart` | Transport in-memory yang merekam byte | interface |
| `bluetooth_printer_transport.dart` | Printer BT paired + izin | `print_bluetooth_thermal`, `permission_handler` |
| `escpos_text.dart` | `sanitizeToAscii`, `truncateDots`, `wrapLines` | — |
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

/// Ketersediaan transport. Bukan bool: pemanggil harus bisa membedakan
/// "izin ditolak" dari "Bluetooth mati" dari "tidak ada printer".
sealed class PrintAvailability {}

final class PrinterReady extends PrintAvailability {}

final class PrinterUnavailable extends PrintAvailability {
  final PrintFailureReason reason;   // permissionDenied | bluetoothOff | noPrinter
  final String message;              // bahasa Indonesia, siap tampil
  const PrinterUnavailable(this.reason, this.message);
}

sealed class PrintResult {}

final class PrintSuccess extends PrintResult {
  final int bytesWritten;
  final String printerName;
  const PrintSuccess({required this.bytesWritten, required this.printerName});
}

final class PrintFailure extends PrintResult {
  final PrintFailureReason reason;
  final String message;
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
  Future<PrintAvailability> availability();
  Future<List<PrinterDevice>> discover();
  Future<void> connect(PrinterDevice device);   // throw = connectFailed
  Future<void> write(Uint8List bytes);          // throw = writeFailed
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
- Android 12+ (`SDK_INT >= 31`): `Permission.bluetoothConnect` + `Permission.bluetoothScan` lewat `permission_handler`; ditolak → `PrinterUnavailable(permissionDenied, …)` tanpa memanggil plugin.
- `BluetoothPrinterTransport.availability()` urut: izin → `bluetoothEnabled` → `PrinterReady` / `PrinterUnavailable(...)`.
- `availablePrinters()` = `for` tiap transport: cek `availability()`, lalu `discover()`, gabung hasil. Transport yang tidak siap dilewati tanpa menghentikan yang lain.
- Android 11 ke bawah: `pairedBluetooths` cukup; tidak ada runtime permission tambahan.

## Persistensi (tanpa migrasi)

| Key `AppSettings` | Nilai |
|---|---|
| `printer_device` | JSON `{"id":"...","name":"...","kind":"bluetooth"\|"builtin"}` |
| `printer_paper` | `"mm58"` \| `"mm80"` (default `mm58`) |

**Satu sumber kebenaran: DB.** Tidak ada `StateProvider` yang di-seed dari future.

```dart
typedef PrinterSettings = ({PrinterDevice? device, PaperWidth paper});

final printerSettingsProvider = FutureProvider<PrinterSettings>((ref) async {
  final repo = ref.watch(guestRepositoryProvider);
  return (
    device: parsePrinterDevice(await repo.getSetting('printer_device')), // rusak → null
    paper: parsePaperWidth(await repo.getSetting('printer_paper')),      // default mm58
  );
});
```

Mutasi: `repo.setSetting(...)` lalu `ref.invalidate(printerSettingsProvider)`. Restore backup ikut membawa dua key ini karena settings di-restore apa adanya.

## Data flow

```
GuestDetailScreen ikon "Cetak badge"
  → settings = ref.read(printerSettingsProvider) (device null → arahkan ke /printer)
  → PrintService.printBadge(guest, badgeConfig, device, paper)
      1. transport = transports.firstWhere(kind == device.kind)
         tidak ada → PrintFailure(noPrinter, …)
      2. availability() bukan PrinterReady → PrintFailure(reason, message)
      3. render bytes                    throw → PrintFailure(renderFailed, …)
      4. connect → write → disconnect    (disconnect di finally)
  → snackbar hijau "Badge terkirim ke printer" / merah reason.message
```

## Byte pipeline

Satuan: 203 dpi → **8 dots/mm**; `mm58` = 384 dots, `mm80` = 576 dots. Matematika layout integer dots.

**QR** — isi QR = `guest.qrPayload` verbatim (JSON plain `QrPayload.toJson()`, dipakai dedup & `BadgePreview`). Round-trip tetap terdeteksi duplikat.

**Blok slip** (58 mm; ×1.5 untuk 80 mm):

| Blok | Aturan |
|---|---|
| Feed | 2 baris |
| Logo | hanya bila `config.showLogo && logoBytes != null`; fit ≤ 288×96 dots (58 mm) / ≤ 432×96 (80 mm), center |
| `eventName` | font A, center, 1 baris, `truncateDots` 32 char |
| Divider | `-` selebar area cetak |
| `nama` | 2×2, center, `wrapLines(maxLines: 2)` lalu `'...'` |
| `instansi` | font A, 1 baris, `truncateDots` (bila `showInstansi`) |
| `noMeja` | `Meja: X`, bold (bila `showNoMeja`) |
| QR | raster, center (bila `showQrCode`) |
| Timestamp | font B, `dd MMM yyyy HH:mm`, locale `id_ID` |
| Tail | feed 3 + `cut()` |

**Ukuran QR.** ECC M; modul termasuk quiet zone 4 modul. Ambil skala integer terbesar `s` dengan `modul × s ≤ maxQrDots` (288 / 480), target `s ≥ 3`, floor 2. Bila `s = 2` masih meluap → ulang sekali dengan ECC L; masih meluap → `throw` (`renderFailed`). QR tidak pernah dipotong diam-diam. `QrPainter.toImageData(maxQrDots)` → `img.decodePng` → `img.copyResize` ke `modul × s` → `Generator.imageRaster(align: center)`.

**Logo rusak.** `logoBase64` bukan base64/PNG valid → logo dilewati + `debugPrint`, **bukan** `renderFailed` (perilaku yang sama dengan `badge_pdf_exporter`).

**Non-ASCII.** CP437 mengacaukan `Café`/kurung kurap. `sanitizeToAscii()` memetakan aksen umum dan smart quotes; sisanya `?` + `debugPrint`. Penanda potong selalu `'...'`, bukan `'…'`. Data QR biner, tidak disentuh.

**Determinisme.** `render()` fungsi murni dari `(guest, config, paper, now, logoBytes)`; `DateTime.now()` tidak dipanggil di dalam.

**Pemetaan error.** `PrinterUnavailable` → `PrintFailure(reason, message)` apa adanya. Renderer throw → `renderFailed`. `connect` throw → `connectFailed`. `write` throw → `writeFailed`. Transport tidak ditemukan atau `discover()` kosong → `noPrinter`. Status printer melaporkan kertas habis → `paperOut`. `disconnect()` selalu dipanggil di `finally`; kegagalannya diabaikan.

**Seleksi device.** `PrintService` **tidak** memilih sendiri: device dari settings. Bila device tersimpan tidak muncul saat `discover()`, UI membuka picker ulang (bukan diam-diam pindah printer).

## UI

Provider baru di `core/providers.dart`:

```dart
final printerTransportsProvider = Provider<List<PrinterTransport>>(
  (ref) => [BluetoothPrinterTransport()],
);
final printServiceProvider = Provider<PrintService>(
  (ref) => PrintService(transports: ref.watch(printerTransportsProvider)),
);
final printerSettingsProvider = FutureProvider<PrinterSettings>(…);   // lihat Persistensi
final printerDevicesProvider = FutureProvider<List<PrinterDevice>>(
  (ref) => ref.watch(printServiceProvider).availablePrinters(),
);
```

**Layar `/printer` (`PrinterSettingsScreen`)** — route baru di `app_router.dart`, masuk `MoreScreen` section "Perangkat":
- status: pakai `printerDevicesProvider`; bila kosong tampilkan pesan dari `availability()` (`permissionDenied` → tombol "Minta izin")
- daftar printer (`nama` + jenis), pilih satu → `setSetting('printer_device', …)` + invalidate
- pilihan lebar kertas 58/80 → `setSetting('printer_paper', …)` + invalidate
- tombol "Cetak Halaman Uji" → `BadgePreview.sampleGuest()` + config aktif

**`GuestDetailScreen`** jadi `ConsumerStatefulWidget`: ikon print di AppBar, `tooltip: 'Cetak badge'`, diganti `CircularProgressIndicator` 18px selama proses; `if (!mounted) return;` setelah tiap `await`; device belum dipilih → arahkan ke `/printer`.

**`BadgeDesignerScreen`** tambah tombol "Test Cetak" memakai `BadgePreview.sampleGuest()` + `_config`.

String UI baru masuk `AppStrings`: `printBadge`, `printSuccess`, `printNoPrinter`, `printPermissionDenied`, `printBluetoothOff`, `printerSettingsTitle`, `paperWidthLabel`, `testPrint`, `requestPermission`.

## Tests

`test/printing/contract_test.dart`
- `PaperWidth.mm58.dots == 384`, `mm80.dots == 576`; `PrintFailure` membawa reason + message non-kosong

`test/printing/fake_transport_test.dart`
- merekam byte, menghitung connect, bisa disetel throw di `connect`/`write`, bisa disetel `PrinterUnavailable`

`test/printing/escpos_text_test.dart`
- `'Café' → 'Cafe'`, `'“Halo”' → '"Halo"'`, `'日本' → '??'`
- `truncateDots` menambahkan `'...'` dan tidak melampaui lebar dots
- `wrapLines(text, width, maxLines: 2)` → maksimal 2 baris, tiap baris ≤ width, kelebihan ditandai `'...'`

`test/printing/badge_thermal_renderer_test.dart`
- output mulai init `1B 40`, berakhir cut `1D 56 …`
- deterministik: input sama → byte identik, dua kali
- tabel skala QR: `(45,288)→6`, `(57,288)→5`, `(77,288)→3`, `(97,288)→2`, `(153,288)→null`, `(57,480)→8`, `(79,480)→6`
- `nama` panjang: wrap 2 baris lalu `...`
- 58 mm vs 80 mm: keduanya memuat header raster `GS v 0`, stream berbeda
- `logoBytes` null vs PNG 4×4: jalur PNG lebih panjang, ada blok raster ekstra
- `logoBase64` rusak → tidak throw, sama seperti logo null (selisih hanya pada byte)
- `instansi`/`noMeja` null → tidak crash, output lebih pendek
- `id` 4000 char → throw setelah retry ECC L
- flag `showQrCode: false` → tidak ada blok raster QR

`test/printing/print_service_test.dart` (fake transport)
- `PrinterUnavailable(permissionDenied)` → `PrintFailure(permissionDenied)`, `write` tidak dipanggil
- tidak ada transport dengan kind cocok → `noPrinter`
- tersedia → `PrintSuccess`, `bytesWritten == bytes.length`, byte terekam
- `connect` throw → `connectFailed`; `write` throw → `writeFailed`; renderer throw → `renderFailed`
- `write` throw → `disconnect` tetap dipanggil
- device tersimpan hilang dari `discover()` → `noPrinter`

`test/printing/guest_detail_print_test.dart` (widget, `ProviderScope` override)
- tap ikon → snackbar sesuai hasil; ikon nonaktif selama proses; device null → tidak memanggil service

`test/printing/printer_settings_screen_test.dart` (widget, fake transport)
- daftar printer tampil, pilih → `AppSettings.printer_device` terisi
- pilih 80 mm → `AppSettings.printer_paper == 'mm80'`
- `availability()` permissionDenied → tombol "Minta izin" muncul

## Dependencies

```yaml
esc_pos_utils_plus: 2.0.4         # pin; butuh image ^4.0.17 (cocok), menarik html ^0.15.0
print_bluetooth_thermal: ^1.2.5   # menarik image ^4.0.17, web, win_ble
image: ^4.13.1                    # eksplisit (kini transitif via pdf)
```

## Non-goals

Batch print, struk ringkasan, print queue/retry otomatis, preview cetak baru, cetak via USB/network/IP, layout badge khusus thermal (layout = `BadgeConfig`), i18n, **adapter Sunmi (004b, tunggu hardware)**.

## Acceptance

- [ ] `flutter analyze --fatal-infos` bersih, `flutter test` hijau (151 + test baru), `dart format` clean
- [ ] `flutter build apk --debug` hijau dengan 3 dependency baru
- [ ] Renderer: byte stream deterministik, QR raster, tabel skala teruji (58 & 80 mm)
- [ ] `PrintService` teruji lewat fake transport (available, 4 jalur gagal, disconnect tetap jalan)
- [ ] `availability()` membedakan permissionDenied / bluetoothOff / noPrinter
- [ ] Tombol "Cetak badge" di `GuestDetailScreen` + "Test Cetak" di `BadgeDesignerScreen`
- [ ] Layar `/printer`: pilih printer + lebar kertas, persist di `AppSettings`
- [ ] Izin Bluetooth dipinta sesuai versi Android, penolakan → pesan jelas
- [ ] **Manual (butuh hardware):** badge tercetak di 58 mm dan 80 mm, QR terbaca scanner aplikasi ini. Belum bisa diverifikasi — nol device.
- [ ] Adapter Sunmi sengaja tidak ada; jalur `builtin` kosong dan `availability()` tidak pernah dipanggil untuk kind itu

## Catatan implementasi (2026-12-15, menyimpang dari rancangan awal)

Semua terverifikasi: `dart format` clean, `flutter analyze --fatal-infos` 0 issue, 202 test hijau, `flutter build apk --debug` hijau.

1. **QR di-raster sendiri**, bukan lewat `QrPainter.toImageData`: pakai `qr` (module count untuk aturan skala) + `image` (kanvas hitam-putih). Hasilnya renderer murni Dart, deterministik, dan tidak butuh `dart:ui`.
2. **`now` wajib** (bukan opsional default `DateTime.now()`) — kalau opsional, klaim "output deterministik" tidak benar.
3. **Timestamp tidak pakai `DateFormat('id_ID')`**: singkatan bulan Indonesia ditulis di renderer, supaya tidak bergantung locale data `intl` (di produksi `main.dart` sudah memanggil `initializeDateFormatting`, tapi renderer harus tetap jalan di test unit biasa).
4. **`feed(3)` dihapus**: `Generator.cut()` sudah menarik kertas 5 baris.
5. **Nama 2×2 dibungkus pada 24 dots/karakter** (16 karakter/baris di 58 mm), bukan 12 — teks 2× lebarnya 2× juga.
6. **Lebar kanvas raster dipadding ke kelipatan 8.** Wajib, bukan preferensi: `_toRasterFormat` di `esc_pos_utils_plus` 2.0.4 menulis ke list fixed-length lewat `insertAll` saat `width % 8 != 0` dan melempar "Cannot add to a fixed-length list". Ditemukan oleh test, bukan oleh hardware.
7. Dependency tambahan di luar rencana: **`qr: ^3.0.3`** (sudah transitive lewat `qr_flutter`, sekarang dideklarasikan eksplisit).
8. `PrintService` menerima `buildBadgeBytes` (typedef) alih-alih objek renderer, supaya jalur `renderFailed` bisa diuji tanpa mengganti subclass.

## Risks

- `esc_pos_utils_plus` 2.0.4 tidak dirawat. Mitigasi: pure Dart, dipin, hanya emit perintah, QR raster milik sendiri.
- Adapter Sunmi (004b) akan memakai `sunmi_printer_plus`, yang hanya Android dan hanya device Sunmi, dan menambah permukaan Gradle. Mitigasi: ditunda sampai ada unitnya, dan port tidak berubah saat ditambahkan.
- `print_bluetooth_thermal` memakai `BLUETOOTH_SCAN` untuk daftar paired di sebagian ROM. Mitigasi: izin dipinta eksplisit, kegagalan izin jadi pesan, bukan crash.
- **Nol device berati jalur cetak fisik 100% belum terbukti.** Yang bisa dibuktikan sekarang: kompilasi (`flutter build apk`), byte stream (test deterministik + struktural), dan orkestrasi (fake transport). Spasi/densitas/kecepatan feed baru ketahuan di cetak pertama.
- Tanpa hardware, kebenaran byte hanya diuji struktural (header, ukuran, urutan). Spasi/densitas bisa masih perlu koreksi setelah cetak pertama — itu kerja verifikasi manual, bukan redesign.