# Plan: QR Scan Box Frame (scanWindow)

## Context
User wants QR detection restricted to visible box frame on scan screens. `ScanScreen` and `KioskScreen` both render a centered square overlay (70% of screen width, centered in full screen via `MediaQuery.of(context).size`) but pass no `scanWindow` to `MobileScanner`, so detection accepts QR anywhere in camera frame. End state: only QR codes inside the visible box trigger detection on both screens; overlay box and `scanWindow` use the same rect.

## Approach

1. **Compute scan rect from actual layout size (not `MediaQuery`) in `scan_screen.dart`.**
   - File: `lib/presentation/screens/scan_screen.dart` (imports line 1-6, `build` lines 136-206, `_ScanOverlay` lines 209-273).
   - Wrap the `body: Stack(...)` children in a `LayoutBuilder` (builder gives `constraints`). Compute rect once:
     ```dart
     final size = constraints.biggest; // logical px of body/stack
     final scanAreaSize = size.width * 0.7;
     final left = (size.width - scanAreaSize) / 2;
     final top = (size.height - scanAreaSize) / 2;
     final scanRect = Rect.fromLTWH(left, top, scanAreaSize, scanAreaSize);
     ```
   - Reuse no existing helper (none exists). Do not use `MediaQuery.of(context).size`: `MediaQuery` returns full screen; body is below `AppBar`, so MediaQuery-based rect is shifted down by appbar+status height and misaligns with the camera preview. LayoutBuilder size matches the `MobileScanner` widget size.
   - `scanWindow` is `Rect?` in widget logical pixels (mobile_scanner 7.5.0, `~/.pub-cache/hosted/pub.dev/mobile_scanner-7.5.0/lib/src/mobile_scanner.dart` lines 103-114, 169).

2. **Pass `scanWindow` to `MobileScanner` in `scan_screen.dart`.**
   - Change line 191 from `MobileScanner(controller: controller!, onDetect: _onDetect),` to `MobileScanner(controller: controller!, onDetect: _onDetect, scanWindow: scanRect),`.
   - Keep `controller` and `onDetect` unchanged.

3. **Make `_ScanOverlay` take the rect (align overlay to same coords as scanWindow) in `scan_screen.dart`.**
   - Change `_ScanOverlay` (line 209) to `class _ScanOverlay extends StatelessWidget { const _ScanOverlay({required this.scanRect}); final Rect scanRect; ... }`
   - In `build` (lines 211-216) remove `MediaQuery`/local size math; use `scanRect.left/top/width/height` for `Positioned` boxes and the cutout hole. Keep all visual properties identical (0.5 black scrim, corner painter color/length/thickness/radius, bottom hint text).
   - Update call site line 192 to `_ScanOverlay(scanRect: scanRect),`.

4. **Apply identical change to `kiosk_screen.dart`.**
   - File: `lib/presentation/screens/kiosk_screen.dart` (build ~lines 169-230, `_KioskOverlay` ~lines 232-290, `MobileScanner` at line 189).
   - Same LayoutBuilder + `scanRect` computation in body Stack.
   - `MobileScanner(controller: controller!, onDetect: _onDetect, scanWindow: scanRect)`.
   - Change `_KioskOverlay` to accept `Rect scanRect` and use it (remove its `MediaQuery` math). Update call site to `_KioskOverlay(scanRect: scanRect)`.
   - Keep kiosk-specific hint text/container and `Colors.black` scaffold background unchanged.

5. **Edge/empty behavior.**
   - If layout size is zero/degenerate (not expected in normal build), `LayoutBuilder` still yields constraints; guard: if `size.width <= 0 || size.height <= 0` render `const SizedBox.shrink()` (no scanner, no crash). Normal case: no guard branch taken.
   - `scanWindow` may be unsupported on some platforms (web) per mobile_scanner; app is Android-targeted (`mobile_scanner` camera). No web handling added (no web target in scope).

## Critical files & anchors
- `lib/presentation/screens/scan_screen.dart:189-206` — `MobileScanner` + `Stack` body; insert `LayoutBuilder`, add `scanWindow`.
- `lib/presentation/screens/scan_screen.dart:209-273` — `_ScanOverlay` currently computes box from `MediaQuery` (wrong ref) and draws cutout/corners; change to take `Rect scanRect`.
- `lib/presentation/screens/kiosk_screen.dart:189-230` — kiosk `MobileScanner` + `Stack` body; same change.
- `lib/presentation/screens/kiosk_screen.dart:232+` — `_KioskOverlay` same MediaQuery-based geometry; change to take `Rect scanRect`.
- `~/.pub-cache/hosted/pub.dev/mobile_scanner-7.5.0/lib/src/mobile_scanner.dart:103-114` — confirms `scanWindow` is `Rect?` in widget logical pixels.

## Verification
Prereq: Android device/emulator with camera, `cd /home/tovi/Projects/buku_tamu_qr`.

1. Static: `flutter analyze --fatal-infos` (from repo root) → no issues.
2. Tests: `flutter test` → all existing tests pass (scan/kiosk screens have no existing widget tests asserting layout; change is constructor-param only).
3. Manual scan screen: `flutter run`, open Scan (`/scan`). 
   - QR code fully **outside** visible box → no navigation/snackbar (no detection). 
   - QR code fully **inside** box → navigates to `/form` with parsed payload.
   - Box corners visually align with detection area (overlay cutout == scanWindow).
4. Manual kiosk: open `/kiosk`. Same inside/outside behavior; kiosk hint text still visible.
5. Regression: torch toggle, camera switch, back/close still work on both screens.

## Assumptions & contingencies
- Assumption: `MobileScanner` fills the `Stack`/body (default). If it does not fill (e.g. aspect-ratio letterbox inside widget differs), `scanWindow` (widget coords) and overlay (same widget coords) still align with each other; detection aligns with visible box. If detection still triggers outside due to platform mapping quirk, enlarge rect symmetrically to `0.8` width (`left/top = 0.1*width / (height-0.8*width)/2`) as fallback — keep overlay and scanWindow equal.
- Assumption: Android-only target; `scanWindow` unsupported on web is out of scope.
- No schema/route/provider changes; no new deps.