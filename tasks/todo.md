# Todo: guest-list-ops

## Phase 1: Foundation

- [x] Task 1: FilterParams sort fields + repository sort
  - Acceptance: `SortField` enum {scannedAt,nama,instansi,noMeja,createdAt} + `sortAsc` (default true) in `FilterParams` with copyWith/==/hashCode/toString; `getFiltered`/`countFiltered` order by chosen field & direction; default = scannedAt desc.
  - Verify: `flutter test` (new FilterParams + sort-order unit tests); `flutter analyze`.
  - Files: `lib/core/models/filter_params.dart`, `lib/data/repositories/guest_repository.dart`, `test/unit_test.dart`
  - Deps: None

- [x] Task 2: Repository bulk mutation + id-fetch methods
  - Acceptance: `updateKehadiranForIds(List<int> ids, bool value) -> Future<int>` affects only given ids; `getByIds(List<int> ids) -> Future<List<GuestModel>>` for bulk export.
  - Verify: `flutter test` (bulk affects only given ids; getByIds returns subset).
  - Files: `lib/data/repositories/guest_repository.dart`, `test/unit_test.dart`
  - Deps: Task 1

## Checkpoint: Foundation
- [x] `flutter analyze` clean
- [x] `flutter test` green incl. new sort + bulk tests

## Phase 2: Core Features

- [x] Task 3: Sort sheet UI in HomeScreen
  - Acceptance: AppBar sort action opens sheet (5 fields × asc/desc); selecting updates `filterParamsProvider` (resets offset to 0); list order matches; active sort shown as chip.
  - Verify: widget test (sheet opens, selection changes order); manual check.
  - Files: `lib/presentation/screens/home_screen.dart`, `test/widget_test.dart`
  - Deps: Task 1

- [x] Task 4: Bulk selection mode (delete / export / mark-hadir)
  - Acceptance: long-press enters selection (checkboxes, select-all); toolbar actions Delete (confirm), Export CSV (share), Mark-Hadir call repo for selected ids, refresh providers, snackbar with count; swipe-delete disabled in selection mode.
  - Verify: widget test (enter mode, select, mark-hadir triggers repo); manual check.
  - Files: `lib/presentation/screens/home_screen.dart`, `lib/presentation/widgets/guest_tile.dart`, `test/widget_test.dart`
  - Deps: Task 2, Task 3

- [x] Task 5: Export filtered CSV action
  - Acceptance: "Export filtered CSV" exports all rows matching current filter (bypasses pagination) via `exportGuestsToCsv(repo.getFiltered(params))`, same header/format; share sheet.
  - Verify: unit test (filtered export equals exporter over getFiltered); manual check.
  - Files: `lib/presentation/screens/home_screen.dart` (or more_screen), `test/unit_test.dart`
  - Deps: Task 1

- [x] Task 6: Re-check-in UX (distinct snackbar)
  - Acceptance: re-scan existing guest updates scannedAt (existing repo) and shows "Re-check-in: <nama>" snackbar distinct from generic duplicate message.
  - Verify: widget/unit test on message; manual check.
  - Files: `lib/presentation/screens/form_screen.dart`, `test/widget_test.dart`
  - Deps: None

## Checkpoint: Complete
- [x] All spec success criteria (1–5) met
- [x] `flutter analyze` clean; `flutter test` green
- [x] Manual: bulk ops, sort, filtered export, re-check-in work end-to-end
- [x] Review with human