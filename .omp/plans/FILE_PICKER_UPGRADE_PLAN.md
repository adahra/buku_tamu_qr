# Plan: Upgrade file_picker to v13.x (fix compileSdk warning)

## Context
`file_picker` v8.3.7 compiled against Android 34, but Flutter 3.47 uses compileSdk 35/36. Warning: "Update this project to use a newer compileSdk of at least 36". Solution: upgrade to `file_picker` 13.4.1 which supports compileSdk 36.

## Approach

1. **Update pubspec.yaml** — change `file_picker: ^8.0.0` → `file_picker: ^13.4.1`
2. **Run dependency upgrade** — `flutter pub upgrade --major-versions`
3. **Fix breaking changes** — v13.x has API changes:
   - `FilePickerResult` → `List<PlatformFile>`
   - `FilePicker.platform.pickFiles()` returns `Future<List<PlatformFile>?>` (was `FilePickerResult?`)
   - `PlatformFile` fields: `path` (nullable), `bytes`, `name`, `size`, `extension`
   - Remove `withData`/`withReadStream` params (use `readData`/`openRead` on `PlatformFile`)
4. **Run codegen** — `flutter pub run build_runner build --delete-conflicting-outputs`
5. **Verify** — `flutter analyze`, `flutter test`, `flutter build apk --debug`

## Critical Files & Anchors

- `pubspec.yaml:25` — dependency version
- Any file using `FilePicker` — search for `FilePicker`, `FilePickerResult`, `PlatformFile`
- `android/app/build.gradle.kts:9` — `compileSdk = flutter.compileSdkVersion` (should auto-resolve after upgrade)

## Verification

```bash
cd /home/tovi/Dokumen/coba_lokal/buku_tamu_qr
flutter pub upgrade --major-versions
flutter pub get
flutter pub run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
flutter build apk --debug
```
Expected: no compileSdk warning, clean analyze, tests pass, APK builds.

## Assumptions & Contingencies

- If breaking changes too extensive: consider staying on v8.x and manually setting `compileSdk = 34` in build.gradle.kts (not recommended long-term)
- If transitive deps conflict: `flutter pub upgrade --major-versions` may need multiple runs
- Check actual usage in codebase first before committing to full upgrade