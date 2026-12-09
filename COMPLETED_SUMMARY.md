# COMPLETED: QR Position Controls for Badge Designer

## Summary

Fixed issue where QR position shifts when size slider adjusted. Added horizontal (kiri/tengah/kanan) and vertical (atas/tengah/bawah) position controls to the Flutter badge designer with sliders.

## Files Modified

- `lib/presentation/widgets/badge_settings_column.dart`: Removed duplicate vertical position sections, made Row widgets const with const children, removed redundant const from Text widgets.

## Changes Detail

### badge_settings_column.dart (lines 189-234 removed)
- Removed 3 duplicate blocks of `Posisi QR Vertikal` UI
- Kept single slider + row of position labels (Atas/Tengah/Bawah)
- Kept single `SizedBox(height: 16)` before Perataan Teks

### const fixes
- Made `Row` widgets `const` with `const` children
- Removed redundant `const` from `Text` widgets inside `const Row`

## Verification

| Check | Result |
|-------|--------|
| `flutter analyze` | 6 pre-existing infos in stats_pdf_exporter.dart only |
| `flutter test` | 99 passed |
| `dart format --set-exit-if-changed .` | Clean |
| `flutter build apk --debug` | Success |

## Alignment Formula

`Alignment((qrHorizontalPercent - 0.5) * 2, (qrVerticalPercent - 0.5) * 2)` — maps 0.0→-1.0, 0.5→0.0, 1.0→1.0 for both axes.

Default vertical position 0.8 (near bottom) avoids collision with text fields stacked in Column.

## Build Artifact

APK built at `build/app/outputs/flutter-apk/app-debug.apk`