# Design Document: Template Portrait Preset

## 1. Overview

The **Template Portrait** preset is a new badge design that matches the layout specified in `docs/desain_template.jpeg` (340×605 portrait) for a portrait-oriented badge measuring 54×90mm. The template image defines the positions of all badge elements (event name, guest name, institution, table number, and QR code) on a portrait badge.

The template aspect ratio (340:605 ≈ 0.562) is very close to the target badge aspect ratio (54:90 ≈ 0.600), making it a natural fit for portrait-badge design.

## 2. Template Analysis

The `docs/desain_template.jpeg` image contains the following structural elements (identified through pixel analysis):

- **Background**: Beige/cream color (#F2E1C3, RGB 242, 225, 195), covering 83.3% of the image
- **Top border/decorative area**: y=0-60px, lightweight ornamental elements along the top edge
- **Event name / logo area**: y=60-80px, dense content spanning central region (x≈70-269), likely the event title
- **Main content area**: y=80-170px, the primary region for guest information with the densest dark-pixel concentration
- **QR code area**: Approximately x=90, y=40, w=120px in template coordinates — a square region suitable for a QR code
- **Separator/mid content**: y=260-280px, narrow content bar at x=86-271 (184px wide)
- **Lower content area**: y=470-520px, lighter content region
- **Bottom border/footer**: y=520-600px, decorative/footer elements

The dark-pixel distribution indicates that the template is designed for a portrait badge where:
- Event name appears at the top
- Guest name (nama) is the prominent central field
- Institution (instansi) appears below the name
- Table number (no_meja) appears below or beside the institution
- QR code is positioned in the upper-mid region, centered horizontally

## 3. Badge Specifications

- **Badge size**: 54×90mm (portrait: width=54mm, height=90mm)
- **Orientation**: Portrait (rotated 90° from the default landscape 90×54mm)
- **DPI**: 72 base DPI, 300 DPI for export (same as existing badges)
- **Physical constants** (from `BadgeLayout`):
  - badgeWidthMm = 54 (portrait width)
  - badgeHeightMm = 90 (portrait height)
  - gapMm = 3 (between badges in multi-badge layouts)
  - borderRadius = 4mm

## 4. Element Positioning (from template)

Based on the template analysis, the Template Portrait preset positions elements as follows:

| Element | Position | Rationale |
|---------|----------|-----------|
| **Event name** | Top of badge, centered | Template y=60-80 region; matches existing presets' eventName placement |
| **QR code** | Upper-mid, centered horizontally, slightly below center | Template QR-like region at x=90 y=40 size=120; qrVerticalPercent=0.75 places it in the upper-mid area |
| **Guest name (nama)** | Center-left to center, below QR | Main content area y=80-170; natural vertical flow after event name and QR |
| **Institution (instansi)** | Below nama, same horizontal area | Standard badge layout; follows nama vertically |
| **Table number (no_meja)** | Bottom area, below instansi or at footer | Template y=470-520 and y=520-600 regions; consistent with bottom-placed fields |

### QR Code Positioning

- **qrHorizontalPercent**: 0.5 (centered horizontally across the 54mm width)
- **qrVerticalPercent**: 0.75 (75% down from top = upper-mid area, matching template's QR-like region)
- **qrSizePercent**: 0.35 (35% of 54mm = ~18.9mm wide QR code, similar proportion to existing presets)

### Margins

- **Inner margins**: 8dp each side (left, right, top, bottom), consistent with the codebase default
- Converting to mm: 8dp @ 72 DPI = 8 × 25.4/72 = 2.82mm each side
- Total horizontal content width: 54 - 2×2.82 = 48.36mm
- Total vertical content height: 90 - 2×2.82 = 84.36mm

### Text Alignment

- **textAlign**: TextAlign.center (center-aligned text, standard for portrait badges)
- All text fields (nama, instansi, no_meja, eventName) use center alignment

## 5. Comparison with Existing Presets

| Preset | qrSizePercent | margins | textAlign |
|--------|--------------|---------|-----------|
| Pernikahan Classic | 0.30 | EdgeInsets.all(10) | center |
| Seminar Corporate | 0.35 | EdgeInsets.all(8) | start |
| Ultah Minimalis | 0.40 | EdgeInsets.all(6) | center |
| **Template Portrait** (new) | **0.35** | **EdgeInsets.all(8)** | **center** |

The Template Portrait uses the same QR size and margins as "Seminar Corporate" but with center alignment like "Pernikahan Classic" and "Ultah Minimalis", making it the most balanced preset for general-purpose portrait badges.

## 6. Usage

The Template Portrait preset will be available in the UI under "Template Preset" alongside the existing presets (Pernikahan Classic, Seminar Corporate, Ultah Minimalis). When selected, it applies the configured `BadgeConfig` with the parameters above, positioning all badge elements according to the template layout.

The preset can be selected in the `BadgeSettingsColumn` widget, and its configuration is persisted via `BadgeConfig` like all other presets.
