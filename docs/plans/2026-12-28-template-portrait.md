# Implementation Plan: Template Portrait Preset

**Goal:** Add a "Template Portrait" badge preset that renders a portrait 54×90mm badge matching the element positions in `docs/desain_template.jpeg`.

**Spec:** `docs/design_template_portrait.md`

**Current state:** `BadgeLayout` hardcodes landscape dimensions (`badgeWidthMm = 90`, `badgeHeightMm = 54`). All rendering paths (widget preview, `renderToImage`, `BadgeCapture`, PDF export, thermal renderer) use these constants. The entire rendering pipeline is orientation-agnostic — it assumes landscape.

---

### Task 1: Model — Add orientation to `BadgeConfig`

**Files:**
- Modify: `lib/core/models/badge_config.dart`
- Test: `test/badge_preset_test.dart`

Add a `BadgeOrientation` enum and `badgeOrientation` field to `BadgeConfig`:

```dart
enum BadgeOrientation {
  landscape(90, 54),
  portrait(54, 90);

  const BadgeOrientation(this.widthMm, this.heightMm);
  final double widthMm;
  final double heightMm;
}
```

Add `badgeOrientation` field (default `landscape`), include in constructor, `copyWith`, `==`, `hashCode`, `toString`.

Update `BadgePreset.fromName` to return the correct orientation:
- Existing presets: `BadgeOrientation.landscape` (unchanged)
- `Template Portrait`: `BadgeOrientation.portrait`

- [ ] Add failing test asserting `Template Portrait` preset has portrait orientation
- [ ] Implement `BadgeOrientation` enum and `badgeOrientation` field
- [ ] Run test to verify pass

---

### Task 2: Layout — Make `BadgeLayout` orientation-aware

**Files:**
- Modify: `lib/core/layout/badge_layout.dart`
- Test: `test/badge_preset_test.dart` (or new `test/badge_layout_test.dart`)

Replace hardcoded constants with functions that take orientation:

```dart
class BadgeLayout {
  // Orientation-aware dimensions
  static double badgeWidth(BadgeOrientation o) => o.widthMm;
  static double badgeHeight(BadgeOrientation o) => o.heightMm;

  static double badgeWidthDp({double scale = 1.0, BadgeOrientation o = BadgeOrientation.landscape}) =>
      mmToDp(o.widthMm) * scale;
  static double badgeHeightDp({double scale = 1.0, BadgeOrientation o = BadgeOrientation.landscape}) =>
      mmToDp(o.heightMm) * scale;
}
```

Keep `badgeWidthMm = 90` and `badgeHeightMm = 54` as deprecated aliases for backward compatibility (or remove them and update all callers).

- [ ] Add failing test for portrait dimensions
- [ ] Implement orientation-aware layout
- [ ] Run test to verify pass

---

### Task 3: Preview — Portrait rendering in `BadgePreview`

**Files:**
- Modify: `lib/presentation/widgets/badge_preview.dart`
- Modify: `lib/presentation/widgets/badge_preview_section.dart`
- Test: `test/extracted_widgets_test.dart` (or new widget test)

Update `BadgePreview` to accept `BadgeConfig` and derive width/height from `config.badgeOrientation`:

```dart
final width = BadgeLayout.badgeWidthDp(scale: scale, o: config.badgeOrientation);
final height = BadgeLayout.badgeHeightDp(scale: scale, o: config.badgeOrientation);
```

Update `renderToImage` similarly.

Update `BadgePreviewSection` to use `config.badgeOrientation` when computing scale for single-pane vs two-pane layouts.

- [ ] Update `BadgePreview` and `renderToImage` to use orientation from config
- [ ] Update `BadgePreviewSection` for correct portrait scaling
- [ ] Run test to verify portrait preview renders correctly

---

### Task 4: PDF Export — Portrait badges in PDF

**Files:**
- Modify: `lib/core/utils/badge_pdf_exporter.dart`
- Test: `test/badge_pdf_exporter_test.dart`

Update `BadgePdfExporter.generate` to:
1. Derive `badgeWidth` and `badgeHeight` from `config.badgeOrientation`
2. Adjust grid dimensions (badgesPerRow × badgesPerCol) for portrait:
   - Landscape 90×54mm: 2 per row × 5 per col = 10 per page
   - Portrait 54×90mm: 3 per row × 2 per col = 6 per page (or keep 2×5 with adjusted margins)
3. Update cut-line drawing for portrait dimensions

- [ ] Add failing test for portrait PDF export
- [ ] Implement orientation-aware PDF layout
- [ ] Run test to verify portrait PDF renders correctly

---

### Task 5: QR PDF Export — Portrait cards in QR PDF

**Files:**
- Modify: `lib/core/utils/qr_pdf_exporter.dart`
- Test: `test/qr_pdf_exporter_test.dart`

Update `buildQrPdf` to derive card dimensions from `config.badgeOrientation`:
- Portrait cards are taller than wide, so adjust `childAspectRatio` and `crossAxisCount` accordingly

- [ ] Add failing test for portrait QR PDF
- [ ] Implement orientation-aware QR PDF layout
- [ ] Run test to verify

---

### Task 6: Thermal Renderer — Portrait output

**Files:**
- Modify: `lib/core/printing/badge_thermal_renderer.dart`
- Test: `test/badge_thermal_renderer_test.dart`

The thermal renderer outputs fixed-width ESC/POS bytes (58mm or 80mm paper). Portrait orientation doesn't change the thermal paper width — the renderer already handles this correctly. However, ensure the QR size and text layout adapt when `config.badgeOrientation` is portrait (e.g., different max QR dots if needed).

- [ ] Verify thermal renderer handles portrait config without changes (or make minimal adjustments)
- [ ] Run test to verify

---

### Task 7: UI — Template Portrait preset chip

**Files:**
- Modify: `lib/presentation/widgets/badge_settings_column.dart`
- Modify: `lib/core/models/badge_config.dart` (already updated in Task 1)

The preset chip list already iterates `BadgePreset.names`, so adding "Template Portrait" to the names list automatically shows the chip. Ensure the chip label and tooltip clearly indicate portrait orientation.

- [ ] Verify "Template Portrait" chip appears in UI
- [ ] Verify selecting it applies portrait orientation

---

### Task 8: Tests — Comprehensive coverage

**Files:**
- Modify: `test/badge_preset_test.dart`
- Modify: `test/badge_pdf_exporter_test.dart`
- New: `test/badge_layout_test.dart`

Add tests:
1. `Template Portrait` preset has portrait orientation
2. Portrait badge dimensions are 54×90mm (not 90×54mm)
3. Portrait PDF export produces valid PDF with correct badge count
4. Portrait QR PDF export produces valid PDF
5. Portrait preview widget renders with correct aspect ratio
6. `BadgeConfig.copyWith(badgeOrientation:)` works correctly
7. Equality/hashCode includes `badgeOrientation`

- [ ] Write all tests
- [ ] Run full test suite: `flutter test`

---

### Task 9: Integration & Verification

**Files:**
- Modify: `lib/presentation/screens/badge_designer_screen.dart` (if needed for orientation toggle)

End-to-end verification:
1. `flutter analyze` — no new issues
2. `flutter test` — all tests pass
3. Manual verification: select "Template Portrait" preset → preview shows portrait badge → export PDF → verify portrait layout

- [ ] Run `flutter analyze`
- [ ] Run `flutter test`
- [ ] Manual verification in browser/device

---

## Self-Review

**Spec coverage:**
- Model (BadgeOrientation, badgeOrientation field) → Task 1
- Layout (orientation-aware BadgeLayout) → Task 2
- Preview rendering → Task 3
- PDF export (badge + QR) → Tasks 4, 5
- Thermal renderer → Task 6
- UI (preset chip) → Task 7
- Tests → Task 8
- Integration & verification → Task 9

**Placeholder scan:** No TBD/TODO. All steps have concrete code changes.

**Type consistency:** `BadgeOrientation`, `badgeOrientation`, `badgeWidth`, `badgeHeight` used consistently across all tasks.
