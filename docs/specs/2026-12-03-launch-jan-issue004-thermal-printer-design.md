# ISSUE-004: Bluetooth Thermal Printer Integration — Design

**Status**: **SUPERSEDED** oleh `2026-12-15-thermal-printer-design.md` (spec ini tidak pernah diimplementasikan; `lib/core/printing/` tidak ada). Checkbox `[x]` di bawah hanya rencana, bukan bukti.
**Branch**: `launch-jan` · **App**: Hadir (`id.hadir.app`) · **Date**: 2026-12-03

## Goal

Add "Cetak Badge" so an organizer can print a guest badge — nama, instansi, nomor meja, QR — to a thermal printer without internet.

## Scope decisions (and why)

| Decision | Choice | Why |
|---|---|---|
| Hardware | **None in hand yet** | Ship to a byte-level contract; defer the physical check |
| Deliverable | **Full path, hardware deferred** | Every layer except the last metre is testable |
| Bluetooth adapter | **Throwing stub only** | A plugin we can't exercise is unverified code in the launch path |
| Byte builder | **`esc_pos_utils_plus`** | Borrow battle-tested byte sequences for printer quirks we cannot test |
| Print jobs | **Single badge only** | Batch is where an unverified transport does the most damage |
| UI when unavailable | **Always show the button** | Discoverable, honest failure path, widget-testable |

Rejected: renderer-only inline transport (untestable flow, hardware swap edits a screen); print-job queue (machinery for a scope we cut); `esc_pos_bluetooth` (no commits since 2021, drags in stale `flutter_bluetooth_basic`); batch + summary receipt (deferred to 004c).

## Architecture

Ports & adapters under `lib/core/printing/`:

| File | Owns | Depends on |
|---|---|---|
| `printer_transport.dart` | `PrinterTransport`, `PrinterDevice`, `PrintResult` | nothing |
| `fake_printer_transport.dart` | in-memory transport recording written bytes | interface |
| `bluetooth_printer_transport.dart` | stub: `isAvailable() → false` | interface |
| `badge_thermal_renderer.dart` | `BadgeConfig` + guest → ESC/POS `Uint8List` | `esc_pos_utils_plus`, `qr_flutter`, `image` |
| `print_service.dart` | resolves logo bytes, renders, connects, writes, maps errors | all of the above |

### Contracts

```dart
abstract interface class PrinterTransport {
  Future<bool> isAvailable();
  Future<List<PrinterDevice>> discover();
  Future<void> connect(PrinterDevice device);
  Future<void> write(Uint8List bytes);
  Future<void> disconnect();
}

sealed class PrintResult {}

final class PrintSuccess extends PrintResult {
  final int bytesWritten;
}

final class PrintFailure extends PrintResult {
  final PrintFailureReason reason;  // unavailable | connectFailed | writeFailed | renderFailed
  final String message;             // Indonesian, user-facing
}

enum PaperWidth {
  mm58(384),
  mm80(576);
  final int dots;                   // 203 dpi → 8 dots/mm
}

class BadgeThermalRenderer {
  Future<Uint8List> render({
    required GuestModel guest,
    required BadgeConfig config,
    PaperWidth paper = PaperWidth.mm58,
    Uint8List? logoBytes,
    DateTime? now,                  // injected for determinism
  });
}

class PrintService {
  PrintService(this._transport);
  Future<PrintResult> printBadge({
    required GuestModel guest,
    required BadgeConfig config,
    PaperWidth paper = PaperWidth.mm58,
  });
}
```

**Boundary rule 1** — the renderer takes `Uint8List? logoBytes`, never `logoPath`. AGENTS.md forbids `dart:io` in shared code; file I/O lives in `PrintService`, so the renderer runs in plain `flutter test`.

**Boundary rule 2** — `PrintService` receives its dependencies and does not read Riverpod providers. The UI layer resolves `badgeConfigProvider` / `paperWidthProvider` and passes values in.

### Data flow (single badge)

```
GuestDetailScreen "Cetak"
  → PrintService.printBadge(guest, config, paper)
      → transport.isAvailable()?  no → PrintFailure(unavailable)
      → transport.discover() → first device, or PrintFailure(unavailable)
      → read logo file → bytes    (skipped when logoPath is null)
      → BadgeThermalRenderer.render(...) → ESC/POS bytes
      → transport.connect(device) → transport.write(bytes) → disconnect()
  → snackbar: "Badge terkirim ke printer" | reason.message
```

### Non-goals

Real Bluetooth discovery/connection and pairing, runtime Bluetooth permissions, printer settings screen, batch print, summary receipt, print preview (existing `BadgePreview` covers it), logo upload (= ISSUE-005), persisting the paper width.

## Byte pipeline

Units: 203 dpi → **8 dots/mm**; `mm58` = 384 printable dots, `mm80` = 576. Layout math stays in integer dots.

**QR content** — `guest.qrPayload` verbatim. It is the canonical plain JSON (`QrPayload.toJson()`, starts with `{`), already used by `BadgePreview` and `GuestDetailScreen`, and dedup is by that exact string. Printing it round-trips: scan → `fromJson` (plain path) → `toJson` → identical → duplicate detected.

**Slip layout** (58mm; ×1.5 for 80mm):

| Block | Rule |
|---|---|
| Feed | 2 lines |
| Logo | only when `logoBytes != null`; fit inside 288×96 dots, centered |
| `eventName` | font A, centered, 1 line, truncate at 32 chars |
| Divider | dashes across printable width |
| `nama` | **2×2 size**, centered, wrap ≤2 lines, then `...` |
| `instansi` | font A, 1 line, truncate |
| `noMeja` | `Meja: X`, bold |
| QR | raster, centered, size by the rule below |
| Timestamp | font B, `dd MMM yyyy HH:mm`, `id_ID` |
| Tail | feed 3, then `cut()` |

**QR sizing.** ECC M, module count includes a 4-module quiet zone. Pick the largest integer scale `s` with `modules × s ≤ maxQrDots` (288 at 58mm, 480 at 80mm), preferring `s ≥ 3` (≈0.375mm/module, the 203 dpi reliability floor) and flooring at `2`. If `s = 2` still overflows, retry once at ECC L; if it still overflows, throw — never silently truncate QR data.

**Bitmap path** — `QrPainter.toImage(size)` → `toByteData(rawRgba)` → `img.Image.fromBytes` → `img.copyResize` to the dot target → `Generator.imageRaster(img, align: posAlign.center)`.

**Non-ASCII text.** Default CP437 garbles `Café` and curly quotes on cheap printers. Text blocks pass through `sanitizeToAscii()`: common accents and smart quotes mapped, everything else → `?` with a `debugPrint`. Truncation marker is `'...'`, never `'…'` — the sanitizer would eat it. QR data is raster and binary-safe, so it is untouched.

**Determinism.** `render()` is a pure function of `(guest, config, paper, now, logoBytes)`; `DateTime.now()` is never called inside, which keeps golden-byte tests stable.

**Failure mapping.** Renderer throw → `renderFailed`. Transport throw → `connectFailed` / `writeFailed`. No transport available, or `discover()` returns an empty list → `unavailable`.

**Device selection** — this issue has no picker, so `PrintService` connects to the first device `discover()` returns. With the stub, `isAvailable()` is already `false`, so that branch is never reached today; 004b replaces it with a user-chosen, persisted device.

## UI & state

Providers live in `core/providers.dart` (AGENTS.md rule):

```dart
final printerTransportProvider = Provider<PrinterTransport>(
  (ref) => BluetoothPrinterTransport(),  // stub today
);
final printServiceProvider = Provider<PrintService>(
  (ref) => PrintService(ref.watch(printerTransportProvider)),
);
final paperWidthProvider = StateProvider<PaperWidth>((ref) => PaperWidth.mm58);
```

In-memory only; persisting the paper choice belongs with the printer picker in 004b.

**`GuestDetailScreen`** becomes `ConsumerStatefulWidget` (plain `StatelessWidget` today). One `bool _isPrinting` guard; AppBar print icon with `tooltip: 'Cetak badge'`, replaced by an 18px `CircularProgressIndicator` while running; `if (!mounted) return;` after every `await`; success → normal snackbar, failure → red snackbar with `reason.message`.

When unavailable the message reads *"Printer belum terhubung — fitur cetak tersedia setelah printer Bluetooth terpasang"*, so it reads as a roadmap item rather than a bug.

**`BadgeDesignerScreen`** gets a "Test Cetak" entry rendering the existing hardcoded sample guest (line 485), so layout can be exercised without real data.

**Strings** are inline Indonesian, matching the existing screens. AGENTS.md says "❌ Hardcode string UI", which the whole codebase already violates; this spec follows the code precedent and flags the contradiction instead of starting a localization refactor inside a printer issue.

## Tests

`test/printing/badge_thermal_renderer_test.dart`
- output starts with init `1B 40`, ends with cut `1D 56 …`
- deterministic: identical inputs → byte-identical output, twice
- QR scale table: `(45, 288) → 6`, `(57, 288) → 5`, `(77, 288) → 3`, `(97, 288) → 2`, `(153, 288) → null`
- `sanitizeToAscii`: `'Café' → 'Cafe'`, `'“Halo”' → '"Halo"'`, `'日本' → '??'`
- long `nama` wraps to 2 lines then appends `...`
- 58mm vs 80mm: both contain a `GS v 0` raster header, streams differ
- `logoBytes` null vs 4×4 PNG: PNG path is longer, has an extra raster block
- null `instansi` + `noMeja` → no crash, shorter output
- 4000-char `id` → throws after the ECC-L retry

`test/printing/print_service_test.dart` (fake transport)
- unavailable → `PrintFailure.unavailable`, `write` never called
- available → `PrintSuccess`, `bytesWritten == bytes.length`, bytes recorded
- `write` throws → `PrintFailure.writeFailed`
- oversized payload → `PrintFailure.renderFailed`

`test/printing/guest_detail_print_test.dart` (widget, `ProviderScope` overrides; the screen touches no DB)
- tap print icon → snackbar text matches result; icon disabled while printing

## Dependencies

Add to `pubspec.yaml`: `esc_pos_utils_plus` (pin the version), and `image` **explicitly** — we need it for the QR bitmap and must not rely on it arriving transitively.

## Acceptance (ISSUE-004)

- [x] Badge byte stream: logo + nama + instansi + noMeja + QR
- [x] Real scannable QR rendered as raster, dot-scale rule tested
- [x] "Cetak Badge" in `GuestDetailScreen` and `BadgeDesignerScreen`
- [x] Transport interface + fake + stub; `flutter build apk --debug` stays green
- [ ] **Deferred → 004b**: badge prints correctly on thermal paper (58mm/80mm), QR scannable from print
- [ ] **Deferred → 004b**: tested on Sunmi V2 and Epson TM-m30

## Follow-ups

- **004b** — real adapter (`print_bluetooth_thermal`), `BLUETOOTH_CONNECT` / `BLUETOOTH_SCAN` runtime flow, printer picker, paper-width persistence, physical verification. Warning: **the Sunmi V2 printer is built-in, not Bluetooth** — it needs a vendor-SDK adapter, which is why `PrinterTransport` carries no Bluetooth concepts.
- **004c** — batch print + summary receipt, with a real job queue if batch proves out.

## Risks

- `esc_pos_utils_plus` is stale (no commits in a year). Mitigated: pure Dart (no AGP/Gradle surface), version-pinned, used only to emit commands, and the QR path is our own raster so a broken native-QR command cannot affect us.
- No hardware means byte correctness is asserted structurally (headers, sizes, ordering), not visually. A real printout may still reveal spacing or density issues; that is 004b's job.
