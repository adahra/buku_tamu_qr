# SPEC: PIN-Protected Deletion & Company Statistics Export

## Problem Statement

How might we secure destructive operations (bulk delete all guests, individual guest delete) with PIN verification, provide company/instansi-level attendance breakdown, and enable exporting attendance statistics for reporting?

## Solution

1. **PIN verification dialog** before "Kosongkan Semua Data" (MoreScreen) and "Hapus Tamu" (swipe-to-delete in GuestListView)
2. **Company/instansi statistics** — extend `GuestRepository.getStats()` to return per-instansi breakdown, add instansi detail to StatsScreen
3. **Statistics export** — CSV and PDF export of attendance statistics (summary + per-instansi), accessible from StatsScreen

## User Stories

1. As an admin, I want to enter my PIN before deleting all guest data, so that accidental or unauthorized bulk deletion is prevented
2. As an admin, I want to enter my PIN before deleting an individual guest via swipe-to-delete, so that accidental deletion is prevented
3. As an event organizer, I want to see attendance statistics grouped by company/instansi, so that I can track participation per organization
4. As an event organizer, I want to export attendance statistics (CSV/PDF) including per-company breakdown, so that I can share reports with stakeholders

## Implementation Decisions

### Architecture
- **Reuse existing PIN infrastructure**: `pinProvider` (StateNotifier), `GuestRepository.savePin/getPin`, default PIN `123456`
- **No new dependencies** — use existing `csv`, `pdf`, `share_plus`, `file_picker`
- **Repository layer** extends: add `getStatsByInstansi()` returning `Map<String, ({int total, int hadir, int tidak, double rate})>`
- **Providers**: add `statsByInstansiProvider` watching `guestListProvider` for auto-refresh
- **UI**: 
  - `PinVerificationDialog` reusable widget (alert with PIN input, validate via `pinProvider`)
  - StatsScreen: add instansi breakdown section + export buttons (CSV/PDF)
  - MoreScreen: wrap `deleteAll` with PIN dialog
  - GuestListView: wrap `deleteById` with PIN dialog

### Database
- No schema changes — `instansi` already exists on `Guests` table (nullable TEXT)
- PIN stored in `AppSettings` table (already implemented)

### Export Format
- **CSV**: Header row + summary rows + per-instansi detail rows
  - Summary: `metric,value` (total, hadir, tidak, rate, peak_hour)
  - Detail: `instansi,total,hadir,tidak,rate`
- **PDF**: A4, portrait; summary cards + table per instansi

### Testing
- Unit tests: `getStatsByInstansi`, PIN verification logic, CSV/PDF exporters
- Widget tests: PinVerificationDialog, StatsScreen export buttons
- Integration: verify auto-refresh after import/delete

## Out of Scope

- Changing PIN from StatsScreen (already in MoreScreen → Ubah PIN)
- Instansi autocomplete/suggestions in form
- Scheduled/automatic export
- Multiple PINs per user / role-based access

## Acceptance Criteria

### PIN Protection
- [ ] "Kosongkan Semua Data" shows PIN dialog, only proceeds if correct PIN entered
- [ ] Swipe-to-delete shows PIN dialog, only deletes if correct PIN entered
- [ ] Wrong PIN shows error, allows retry
- [ ] Cancel on PIN dialog aborts operation

### Company Statistics
- [ ] StatsScreen shows list of instansi with totals (hadir/tidak/rate)
- [ ] Instansi with null/empty grouped as "Tanpa Instansi"
- [ ] Auto-refresh when guest data changes (import, delete, add)

### Export
- [ ] CSV export button on StatsScreen produces valid file with summary + detail
- [ ] PDF export button on StatsScreen produces readable A4 document
- [ ] Share sheet opens after export to save/send file

---

**Source**: User request + codebase audit (scouts)