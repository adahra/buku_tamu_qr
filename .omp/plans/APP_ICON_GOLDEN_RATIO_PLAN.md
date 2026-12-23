# Plan: App Icon with Golden Ratio Geometry

## Context
Create a new app icon for "hadir" (guest registration via QR code, Flutter Android) using golden ratio geometry. Recommended approach: Golden Ratio "H" Monogram (Option B from brainstorming).

## Approach

### Step 1: Create SVG source icon (vector)
- **Target**: `assets/icon/app_icon.svg` (new file)
- **Design**: Square canvas (1024×1024) containing golden rectangle (1:1.618)
  - Outer circle touching square edges
  - Letter "H" centered, vertical bars touching circle
  - Four small QR-dot motifs at circle quadrants
  - Colors: Dark background `#0B0F19`, Gold accent `#C9A227`, White "H" `#FFFFFF`
- **Implementation**: Write raw SVG XML (no external deps)

### Step 2: Generate raster exports from SVG
- **Tool**: Use `flutter pub run flutter_launcher_icons` or manual `convert` (ImageMagick) or Dart script
- **Outputs**:
  - `assets/icon/app_icon.png` → 1024×1024 (source)
  - `assets/brand/app_icon.png` → 512×512
  - Android mipmaps: 48, 72, 96, 144, 192 (mdpi to xxxhdpi)
- **Command**: `flutter pub run flutter_launcher_icons:main` after config in `pubspec.yaml`

### Step 3: Configure flutter_launcher_icons
- **Target**: `pubspec.yaml` → add `flutter_icons` section
- **Config**: `image_path: "assets/icon/app_icon.svg"`, `android: true`, `ios: false`, `remove_alpha_ios: true`

### Step 4: Verify and build
- Run `flutter pub get && flutter pub run flutter_launcher_icons:main`
- Verify generated mipmaps in `android/app/src/main/res/mipmap-*/ic_launcher.png`
- Run `flutter build apk --debug` to confirm icon appears

## Critical Files & Anchors
- `assets/icon/app_icon.svg` — new vector source (create)
- `pubspec.yaml` — add flutter_icons config (edit)
- `android/app/src/main/res/mipmap-*/ic_launcher.png` — verify outputs (read)

## Verification
- **Visual**: Open generated 1024×1024 PNG, confirm golden ratio proportions, centered H, gold accent visible
- **Android**: `flutter build apk --debug`, install on device/emulator, verify launcher icon appears correctly
- **CI**: `flutter analyze` passes, no new warnings

## Assumptions & Contingencies
- **Color preference**: Using proposed palette (dark + gold + white). If user has brand colors, will swap hex values in SVG before generation.
- **flutter_launcher_icons supports SVG**: Yes (since v0.13+). If fails, fallback: render SVG to 1024×1024 PNG first with `cairosvg` or `resvg`, then use PNG as source.
- **No iOS**: `ios: false` since Android-only app.