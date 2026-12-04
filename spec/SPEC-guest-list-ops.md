# Spec: guest-list-ops — V1

Module id: `guest-list-ops` (from `spec/capability-map.md`).
Build order position: 1 (first).

## Objective
Give the single-device, single-event operator fast list-management tools for a
100–1,000 guest event: act on many guests at once, sort the list, export exactly
the filtered subset, and re-check-in a returning guest without confusion.

User stories:
- As operator, I select multiple guests and delete / export / mark-hadir in one action.
- As operator, I sort by nama / instansi / noMeja / scannedAt / createdAt, asc or desc.
- As operator, I export CSV of only the currently filtered guests.
- As operator, I re-scan a returning guest and see `scannedAt` refresh with a clear "re-check-in" message.

## Tech Stack
Flutter 3.13+, Dart 3, Drift + sqlite3_flutter_libs, Riverpod + riverpod_annotation,
go_router, csv, share_plus, intl. No new dependencies.

## Commands
```
flutter pub get
flutter pub run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
flutter test --coverage
flutter build apk --debug
```

## Project Structure
```
lib/
├── core/
│   ├── models/filter_params.dart     # + sortBy, sortAsc fields
│   ├── providers.dart                # unchanged (family providers already generic)
│   └── utils/csv_exporter.dart       # unchanged (reused for filtered export)
├── data/repositories/
│   └── guest_repository.dart         # + updateKehadiran(ids, value), sort in getFiltered/countFiltered
└── presentation/
    └── screens/home_screen.dart      # + selection mode, sort sheet, filtered export, re-check-in UX
test/
└── unit_test.dart                    # + sort + bulk repo tests
```

## Code Style
```dart
// FilterParams gains a stable enum + direction; default = current behavior (scannedAt desc).
enum SortField { scannedAt, nama, instansi, noMeja, createdAt }

// Repository bulk mutation returns affected row count.
Future<int> updateKehadiranForIds(List<int> ids, bool value) async { ... }

// Selection is HomeScreen-local state; no provider.
final Set<int> _selectedIds = {};
```

## Testing Strategy
- Framework: `flutter_test` (existing `test/unit_test.dart`).
- Unit: `FilterParams` sort copyWith/equality; `GuestRepository.getFiltered` sort
  ordering (asc/desc per field); `updateKehadiranForIds` affects only given ids;
  filtered CSV export equals `exportGuestsToCsv(getFiltered(params))`.
- Widget: HomeScreen enters selection mode, select-all, bulk mark-hadir triggers
  repo call + snackbar; sort sheet changes order.
- Coverage: keep existing bar; new repo methods covered by unit tests.

## Boundaries
- Always: run `flutter analyze` + `flutter test` before done; invalidate
  `filteredGuestListProvider` / `filteredGuestCountProvider` / `guestListProvider`
  after any mutation; `try/catch` + `debugPrint` on repo/UI actions.
- Ask first: any Drift schema/migration change (none expected here).
- Never: edit `.g.dart` manually; add a dependency; change CSV header format
  (`id,nama,instansi,no_meja,scanned_at`) — filtered export reuses same exporter.

## Success Criteria
1. Multi-select mode: long-press or toolbar toggle enters selection; select-all;
   bulk Delete (confirm dialog), bulk Export CSV (share sheet), bulk Mark-Hadir
   each act on exactly the selected ids and refresh list.
2. Sort sheet offers 5 fields × asc/desc; list order matches; default unchanged
   (scannedAt desc); sort persists in `FilterParams` and survives filter chips.
3. "Export filtered CSV" action exports all rows matching current filter
   (bypasses pagination), same header/format as existing export.
4. Re-scanning an existing guest updates `scannedAt` to now and shows a distinct
   "Re-check-in: <nama>" snackbar (not the generic duplicate message).
5. `flutter analyze` clean; `flutter test` green incl. new tests.

## Out of Scope (Deferred)
- Event/session scoping — single event one-off (map-level deferral).
- Cloud sync / multi-device merge — single device only.
- Thermal printing — pre-printed badges.
- Custom fields UI — belongs to `registration` module.
- Statistics dashboard — belongs to `insights` module.

## Open Questions
1. Bulk mark-hadir: set `kehadiran=true` only, or also refresh `scannedAt`? (assumed: only kehadiran)
2. Selection entry gesture: long-press vs always-visible toolbar checkbox? (assumed: long-press + toolbar toggle)
3. Re-check-in: keep current form flow with clearer message, or add a dedicated
   quick "re-check-in" button on guest detail? (assumed: clearer message in existing flow)