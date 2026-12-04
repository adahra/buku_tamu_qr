# Implementation Plan: guest-list-ops

Source spec: spec/SPEC-guest-list-ops.md

## Overview
Add list-management tools to the single-event operator: bulk multi-select
(delete / export / mark-hadir), sort options, filtered CSV export, and clear
re-check-in UX. No schema change, no new dependency.

## Architecture Decisions
- Sort lives in `FilterParams` (new `SortField` enum + `sortAsc` bool), default
  `scannedAt desc` = current behavior. Family providers already generic → no provider change.
- Bulk mutations are new `GuestRepository` methods returning affected counts.
- Selection is HomeScreen-local `Set<int>` state (no provider), entered via long-press + toolbar toggle.
- Filtered export reuses `exportGuestsToCsv` over `repo.getFiltered(params)` (bypasses pagination).
- Re-check-in: DB already updates `scannedAt` on duplicate; only UX message changes.

## Task List

### Phase 1: Foundation
- [x] Task 1: FilterParams sort fields + repository sort
- [x] Task 2: Repository bulk mutation + id-fetch methods

### Checkpoint: Foundation
- [ ] `flutter analyze` clean; unit tests for sort + bulk green

### Phase 2: Core Features
- [x] Task 3: Sort sheet UI in HomeScreen
- [x] Task 4: Bulk selection mode (delete / export / mark-hadir)
- [x] Task 5: Export filtered CSV action
- [x] Task 6: Re-check-in UX (distinct snackbar)

### Checkpoint: Complete
- [ ] All spec success criteria met; analyze + test green; manual flow works

## Risks and Mitigations
| Risk | Impact | Mitigation |
|------|--------|------------|
| Sort + pagination offset interaction | Med | Reset offset to 0 when sort changes |
| Bulk delete partial failure | Med | try/catch per batch, report count, invalidate providers |
| Selection mode vs Dismissible conflict | Low | Disable swipe-delete while in selection mode |
| Filtered export loads large set | Low | 100–1,000 scale fine; single getFiltered call |

## Open Questions
- Bulk mark-hadir also refresh scannedAt? (assumed no)
- Selection gesture: long-press + toolbar toggle (assumed)
- Re-check-in: clearer message in existing flow (assumed)