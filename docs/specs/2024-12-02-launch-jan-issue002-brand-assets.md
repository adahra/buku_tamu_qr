# ISSUE-002: Design App Icon & Brand Assets

## Done

- **App icon (512×512)**: `assets/brand/app_icon.png` (indigo `#3F51B5` + amber `#FFB300`, QR frame + checkmark). Generated via Pillow.
- **Adaptive icon**: `assets/brand/app_icon_foreground.png` (foreground), background `#3F51B5`. Generated via Pillow.
- **Feature graphic (1024×500)**: `assets/brand/feature_graphic.png` — generated via Pillow.
- **Screenshot templates**: `assets/brand/screenshots/*-{phone,tablet}.svg` (7 frames × 2 sizes). Placeholders for manual screenshot capture.
- **pubspec.yaml**: `flutter_launcher_icons` now points to brand assets; ran `flutter pub run flutter_launcher_icons` to regenerate Android mipmaps.
- **Android**: `colors.xml` has `ic_launcher_background` `#3F51B5`, mipmaps regenerated.

## Files

- `assets/brand/app_icon.png`
- `assets/brand/app_icon_foreground.png`
- `assets/brand/feature_graphic.png`
- `assets/brand/screenshots/*.svg`
- `android/app/src/main/res/values/colors.xml` (updated)
- `android/app/src/main/res/mipmap-*/*` (regenerated)
- `android/app/src/main/res/drawable-*/ic_launcher_foreground.png` (regenerated)
- `pubspec.yaml` (`flutter_launcher_icons` config)

## Acceptance checklist (from ISSUE-002)

- [x] Create app icon (512×512): QR frame + checkmark, indigo `#3F51B5` + amber `#FFB300`
- [x] Generate adaptive icon (foreground + background layers)
- [x] Create feature graphic (1024×500) for Play Store
- [x] Create phone/tablet screenshots templates (7 frames each)
- [x] Export all to `assets/brand/` + update `pubspec.yaml` icons

## Notes

- Screenshots are SVG templates; replace with real device captures before Play Store upload.
- `flutter analyze` was run earlier (pre-existing warnings). Recommend running `flutter pub get` and `flutter build apk --debug` to verify icons render on device.