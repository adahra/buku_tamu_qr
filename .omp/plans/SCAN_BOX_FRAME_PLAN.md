# Plan: QR Scan Box Frame (scanWindow)

## Context
User wants QR code detection restricted to a visible box frame on scan screen. Currently `_ScanOverlay` renders a centered square (70% of screen width) with corner markers. Need to add `scanWindow` parameter to `MobileScanner` matching this area so detection only occurs inside the box.

## Approach

### Step 1: Calculate scanWindow Rect
The overlay uses:
- `scanAreaSize = screenWidth * 0.7` (square)
- `left = (screenWidth - scanAreaSize) / 2` → 15% from left
- `top = (screenHeight - scanAreaSize) / 2` → vertically centered

In relative coordinates (0.0–1.0) of **camera preview**:
- `left = 0.15`
- `top = 0.15` (approximate, assuming preview ~screen)
- `width = 0.7`
- `height = 0.7`

Use `Rect.fromLTWH(0.15, 0.15, 0.7, 0.7)` as scanWindow.

### Step 2: Add scanWindow to MobileScanner
Edit `lib/presentation/screens/scan_screen.dart`:
```dart
MobileScanner(
  controller: controller,
  onDetect: _onDetect,
  scanWindow: Rect.fromLTWH(0.15, 0.15, 0.7, 0.7), // matches overlay box
),
```

### Step 3: Verify
- Run `flutter run` on device/emulator
- Point camera at QR code **outside** box → no detection
- Point camera at QR code **inside** box → detection works
- Visual overlay corners should align with detection area

## Critical Files & Anchors
- `lib/presentation/screens/scan_screen.dart` line 101: `MobileScanner` widget — add `scanWindow` parameter
- `lib/presentation/screens/scan_screen.dart` lines 112-115: overlay dimensions reference

## Verification
```bash
flutter run
# Test: QR outside box = no beep/navigation; QR inside box = navigates to /form
```

## Assumptions & Contingencies
- Camera preview fills screen with same aspect ratio → scanWindow coords match overlay
- If preview has letterboxing (different aspect), scanWindow may not perfectly align → adjust top/height based on preview aspect ratio using `controller.value.previewSize` if available
- Fallback: use `Rect.fromLTWH(0.1, 0.1, 0.8, 0.8)` slightly larger to ensure coverage