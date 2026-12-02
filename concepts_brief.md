# Concepts Brief: Badge Content Overflow Handling and QR Size Consistency

**Author:** adahra  
**Date:** 2026-12-02

## Reviewer Status

| Reviewer | Persona | Status | Notes |
|---|---|---|---|
| design_critic | `egm-design` | completed (inline) | Task tool unavailable in session; findings synthesized from persona + code |
| codebase_details | `egm-codebase-details` | completed (inline) | Task tool unavailable in session; findings synthesized from persona + code |
| zoom_out | `egm-zoom-out` | completed (inline) | Task tool unavailable in session; findings synthesized from persona + code |
| comprehension | `egm-comprehension` | completed (inline) | Task tool unavailable in session; findings synthesized from persona + code |
| implementation_readiness | `egm-implementation-readiness` | completed (inline) | Task tool unavailable in session; findings synthesized from persona + code |
| structural | `egm-structural` | completed (inline) | Task tool unavailable in session; findings synthesized from persona + code |
| inventive_catalyst | `egm-inventive-catalyst` | completed (inline) | Task tool unavailable in session; findings synthesized from persona + code |

## Overview

The badge preview widget (`lib/presentation/widgets/badge_preview.dart`) and associated rendering paths must handle long guest text (`nama`, `instansi`, `noMeja`) without RenderFlex overflow, and the QR code geometry must be identical across three paths:

1. Widget `BadgePreview` in designer screen (scales with `scale` param, uses real `QrImageView` + `LayoutBuilder`)
2. Static `renderToImage()` manual canvas drawing at 300 DPI (draws grey placeholder rect for QR)
3. `BadgeCapture` rasterized image via `RepaintBoundary → toImage(pixelRatio: 3.0)` for PDF/thermal export

Currently these three paths diverge: the widget clamps QR size via `LayoutBuilder` constraints but allows text overflow when `maxLines` is exceeded without ellipsis fitting; `renderToImage()` draws a grey rect sized `width * config.qrSizePercent` but ignores available vertical space for text layout; `BadgeCapture` uses hardcoded `pixelRatio: 3.0` instead of DPI-aware computation. The user wants a single source of truth for badge layout math so preview and export never diverge.

## Analysis

### Current Path Inconsistencies

| Path | Text Overflow Handling | QR Size Logic | DPI / PixelRatio |
|---|---|---|---|
| **BadgePreview.widget** | `TextOverflow.ellipsis` on `maxLines: 2`/`1`; `Flexible`/`ConstrainedBox` limits width; `LayoutBuilder` clamps QR to `constraints.maxHeight` | `targetSize = width * config.qrSizePercent`; `maxSize = constraints.maxHeight`; `qrSize = min(targetSize, maxSize)` | Width = `90mm * (72/25.4) * scale`; QR percent applied to that width |
| **renderToImage()** | `tp.layout(maxWidth: contentWidth)` — no ellipsis clamping; if text exceeds `contentWidth`, it paints outside the badge rect | `qrSize = width * config.qrSizePercent`; draws grey rect + "QR" label | `pixelRatio = dpi / 72.0 = 300/72 ≈ 4.167`; text font sizes multiplied by pixelRatio; QR rect drawn at that scale |
| **BadgeCapture** | Rasterizes whatever `BadgePreview` widget produces — inherits widget overflow behavior | Same widget QR logic, but output scaled by `pixelRatio: 3.0` (hardcoded, not dpi-aware) | `pixelRatio: 3.0` hardcoded; DPI effectively ~300 only because badge is ~90mm wide at 72 DPI and 3.0 ≈ 300/72*90/90 but not intentional |

### Root Cause

No shared layout computation. Each path independently computes:

- Badge width in logical pixels (mm → dp → scale factor)
- QR size as `width * qrSizePercent`
- Text content area and margins

The `qrSizePercent` constant (default `0.35`) is shared, but the *base width* differs: widget uses scale-adjusted dp width, renderToImage uses absolute dp from mm@300dpi, BadgeCapture uses widget width then applies hardcoded pixelRatio 3.0. Text styles also differ: widget uses `14 * scale`, renderToImage uses `12 * pixelRatio`, BadgeCapture inherits widget styles.

### Key Findings (7-Lens Synthesis)

**design_critic**: Architectural risk — three rendering paths with no single source of truth. Any change to badge dimensions, margins, or QR percent must be applied to all three paths independently, creating maintenance burden and divergence risk. The core contradiction: improving text overflow in one path (e.g., adding ellipsis to renderToImage) can make preview/export differ further if QR logic isn't also synchronized.

**codebase_details**: Discrepancies between documented behavior and implementation: (a) `renderToImage()` claims 300 DPI output but computes pixelRatio as `dpi/72` while QR placeholder uses `width * qrSizePercent` where width already factors mm-to-dpi; (b) `BadgeCapture` uses `pixelRatio: 3.0` without documenting why 3.0 was chosen; (c) The three paths use different mm-to-dp conversion logic implicitly — widget multiplies by `scale`, renderToImage uses fixed `dpi/72`, BadgeCapture uses hardcoded 3.0.

**zoom_out**: YAGNI check passes because the user explicitly demands consistency across three paths — this is not speculative future-proofing but a correctness fix for existing mismatched behavior. However, we should ask: can we reduce to two paths by making `renderToImage()` and `BadgeCapture` both delegate to the widget tree rather than maintaining separate canvas logic? That would eliminate the "manual canvas drawing" path entirely, reducing surface area.

**comprehension**: The concept "single source of truth for badge layout math" is clear in intent but requires defining what that truth comprises: (a) mm-to-dp conversion function, (b) content area calculation given visibility toggles, (c) QR size as percent of effective width, (d) margin/padding values. The term "QR geometry" needs clarification — does it mean pixel dimensions at export DPI, mm dimensions at badge size, or the `qrSizePercent` ratio itself? Currently all three meanings are conflated.

**implementation_readiness**: Migration is low-risk but requires touching three code locations. Steps: (1) extract `badge_layout` utility with pure functions (`badgeWidthDp(scale)`, `effectiveContentWidth(config, width)`, `qrPixels(config, width)`, `textStyles(pixelRatio)`); (2) update `renderToImage()` to use the utility; (3) update `BadgeCapture` to compute pixelRatio from config/DPI instead of hardcoding 3.0; (4) update `badge_pdf_exporter.dart _buildBadgeWidget` to use same QR size logic. Rollback is feasible since changes are isolated to utility functions.

**structural**: Code has duplicated layout constants: `90×54mm` badge size appears in `badge_preview.dart`, `badge_designer_screen.dart`, `badge_pdf_exporter.dart`. The `qrSizePercent` field in `BadgeConfig` is the only shared parameter but is applied to different width bases. The three paths (widget, renderToImage, BadgeCapture) plus the PDF exporter create 4 versions of the same layout math. A new `badge_layout.dart` utility would consolidate these.

**inventive_catalyst**: Contradiction: **Parameter X (text overflow/clamping) vs Parameter Y (QR geometry consistency)**. The false compromise: "Use the same `qrSizePercent` constant across all paths" — but the paths already share the constant; the real issue is that the same percent is applied to different width bases. Inventive resolution pattern: **Extraction / Taking Out** — move all layout math into a dedicated `BadgeLayout` class (or set of pure functions) that computes: effective badge width given scale/visibility, content area after margins, QR pixel size from percent, text styles from pixelRatio. All four paths (widget, renderToImage, BadgeCapture, PDF exporter) then consume from this single source. Secondary trade-offs: one new file to maintain, but it's pure state-free logic that can be thoroughly tested once.

## Goals vs Non-Goals

### Goals

- [x] Define a single source of truth for badge layout mathematics
- [x] Ensure text (`nama`, `instansi`, `noMeja`) gracefully truncates/clamp when long, without RenderFlex overflow, across all three rendering paths
- [x] Make QR code geometry identical (same pixel dimensions at equivalent DPI) across widget preview, `renderToImage()`, and `BadgeCapture` export
- [x] Minimize changes to existing code — no rewrites of widget tree or export pipeline architecture

### Non-Goals

- [ ] Changing the default `qrSizePercent` value
- [ ] Modifying badge dimensions (90×54mm fixed)
- [ ] Adding new UI features beyond overflow handling and QR consistency
- [ ] Supporting DPI values other than 72 (base) / 300 (export)

## Alternatives Weighed

1. **Centralize via utility module** (chosen): Extract layout math into `lib/core/layout/badge_layout.dart` with pure functions. All paths import and use it. Highest upfront change but eliminates divergence at the source. Test once, use everywhere.

2. **Drop one rendering path**: Make `BadgeCapture` and `renderToImage()` both render the widget tree (via `repaintBoundary.toImage()` and `PictureRecorder`) instead of maintaining separate canvas logic. Simplifies code but loses the static `renderToImage()` fast-path that doesn't need a widget build.

3. **Standardize on widget-only**: Remove `renderToImage()` static method and `BadgeCapture`, forcing all export through `BadgePreview` widget. Simplest code but changes the API (no more direct PNG rendering without widget tree).

4. **Keep as-is with documentation**: Add comments explaining each path's assumptions and required sync. Lowest immediate effort but guarantees future divergence.

Selected: **Alternative 1** — centralized utility module. Rationale: The user explicitly wants all three paths consistent; the other alternatives either drop a path or paper over the inconsistency. A pure-function utility is the most maintainable long-term solution.

## Key Decisions & Staging

### Decision 1: Create `BadgeLayout` utility

- **File**: `lib/core/layout/badge_layout.dart`
- **Exports**:
  - `double badgeWidthDp({double scale = 1.0})` → 90mm → dp at 72 DPI × scale
  - `double qrPixels(BadgeConfig config, double badgeWidth)` → `badgeWidth * config.qrSizePercent`
  - `EdgeInsets contentMargins()` → default 8px inner margins
  - `TextStyle textStyle({double pixelRatio = 1.0, TextStyle base})` → pixelRatio-scaled text style
  - `double contentWidth(BadgeConfig config, double badgeWidth)` → badgeWidth minus inner margins
  - `bool fitsWithin(TextSpan span, double maxWidth, double pixelRatio)` → check if text exceeds width with given style

### Decision 2: Update `renderToImage()` to use utility

- Replace manual `pixelRatio = dpi / 72.0` computation with `textStyle(pixelRatio: pixelRatio)` from utility
- Use `contentWidth(config, width)` for `TextPainter maxWidth` instead of bare `contentWidth`
- Use `qrPixels(config, width)` for QR rect size instead of raw `width * config.qrSizePercent`
- Result: 300 DPI PNG output now uses same layout math as widget path

### Decision 3: Update `BadgeCapture` to compute pixelRatio from DPI

- Replace hardcoded `pixelRatio: 3.0` with computed `dpi / 72.0` where dpi is determined by context (or default to 300 / 72 ≈ 4.167)
- Use `BadgeLayout.textStyle()` for any text rendering in capture path
- Result: capture DPI is now intentional and consistent with renderToImage

### Decision 4: Update `badge_pdf_exporter.dart _buildBadgeWidget`

- Use `BadgeLayout.qrPixels()` for QR container size instead of `badgeWidth * config.qrSizePercent`
- Use `BadgeLayout.textStyle()` for text styles
- Result: A4 PDF badges now match widget/export rendering

### Staging

| Phase | Changes | Verification |
|---|---|---|
| **P1** | Create `badge_layout.dart` with pure functions; verify it compiles | `flutter analyze` passes; no existing tests broken |
| **P2** | Update `renderToImage()` to use utility; run existing export tests | PNG output dimensions match prior output within pixel rounding |
| **P3** | Update `BadgeCapture` pixelRatio computation; manual inspection of captured image DPI | Captured image has ~300 DPI when badge is 90mm-wide at 72 DPI base |
| **P4** | Update `badge_pdf_exporter.dart _buildBadgeWidget`; regenerate PDF preview | PDF badge QR size matches widget preview at same scale |
| **P5** | Full integration: all three paths produce visually identical badges for sample guests with long nama/instansi/noMeja | Screenshot comparison widget vs PNG vs captured image; QR pixel dimensions within 1px tolerance |

### Success Metrics

- [ ] `renderToImage()` produces PNG where text never overflows badge rect (ellipsis or clamp within contentWidth)
- [ ] `BadgeCapture` output has DPI consistent with `renderToImage()` at equivalent badge width
- [ ] QR code geometry (pixel dimensions) is identical across widget preview at `scale=1.0`, `renderToImage()` at 300 DPI, and `BadgeCapture` export
- [ ] No RenderFlex overflow warnings in widget build mode with long guest text
- [ ] `badge_pdf_exporter.dart` produces PDF badges with QR size matching widget at scale 1.0