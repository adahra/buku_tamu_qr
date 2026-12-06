# Reception Kiosk, Real-Time Stats, and Filtered CSV Export — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use forge-anything:subagent-driven-development (recommended) or forge-anything:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Transform buku_tamu_qr into a production-ready office reception kiosk with auto-checkin, real-time attendance dashboard, and filtered data export. Features are scoped to the "single permanent installation / office reception" deployment model.

**Architecture:** Build on existing Riverpod + Drift + go_router stack. New routes: `/kiosk` (dedicated full-screen scanner with auto-submit). Provider extensions: `statsProvider` gains today/this-week counters and unique instansi count. Existing code (stats screen, CSV export, filter UI) reused where possible.

**Tech Stack:** Flutter 3.13, Dart 3, drift, go_riverpod 1.18, mobile_scanner 7.5, share_plus 13.3, csv 8.0.

**Filenames to create/modify:**
- `lib/presentation/screens/kiosk_screen.dart` — full-screen scanner with auto-submit
- `lib/presentation/router/app_router.dart` — add `/kiosk` route
- `lib/data/repositories/guest_repository.dart` — `getStats()` gain `today`, `thisWeek`, `uniqueInstansiCount`
- `lib/core/providers.dart` — extend `statsProvider` to new record fields
- `lib/presentation/screens/home_screen.dart` — add "Export CSV (Filter)" to More screen item
- `test/unit_test.dart` — add/k-update tests for new stats counts and kiosk auto-submit
- `docs/plans/2026-12-07-reception-kiosk-stats-filter-export.md` — this plan

---
## Task 1: Kiosk Screen + Route

### Task 1.1: Create KioskScreen
**Files to create:** `lib/presentation/screens/kiosk_screen.dart`

- [ ] Write widget that builds a full-screen `MobileScanner` (no app bar, no bottom nav)
- [ ] Include subtle scan overlay (semi-transparent rect centered)
- [ ] Add a "Back" button top-left to exit kiosk and return to `/`
- [ ] On valid QR decode: auto-play system haptic (select), play short success tone if available, push `/form` with `{'qrPayload': payload, 'kioskMode': true}`
- [ ] On invalid/empty QR: short error haptic + snackbar "QR tidak valid" and stay in scanner
- [ ] After dispose: stop controller, remove observer

### Task 1.2: Add /kiosk route in app_router.dart
**Files to modify:** `lib/presentation/router/app_router.dart`

- [ ] Add `GoRoute(path: '/kiosk', ...)` after existing `/scan` route
- [ ] `builder` creates `KioskScreen`
- [ ] `parentNavigatorKey: rootNavigatorKey` (same as other routes)
- [ ] Pass `kioskMode` flag via route extra if needed (or use query param)

### Task 1.3: Extend FormScreen to support kiosk mode
**Files to modify:** `lib/presentation/screens/form_screen.dart`

- [ ] Accept optional `bool kioskMode` (default false)
- [ ] When `kioskMode` is true: show persistent "Simpan & Lanjut Scan" button below form
- [ ] After `_save()` succeeds: show snackbar "Check-in berhasil", then `context.pop()` back to kiosk instead of `/`
- [ ] When not kiosk mode: existing behavior (pop to `/`)

### Task 1.4: Wire FAB → /kiosk from HomeScreen
**Files to modify:** `lib/presentation/screens/home_screen.dart`

- [ ] Option A (quick): Add a second FAB or change existing FAB to push `/kiosk`
- [ ] Option B: Replace FAB with "Mulai Scan Kiosk" button in app bar
- [ ] Document the choice in plan; keep existing FAB → `/scan` for normal use, new path → kiosk

---
## Task 2: Statistics Dashboard — Add Today/This-Week/Unique Instansi

### Task 2.1: Extend GuestRepository.getStats()
**Files to modify:** `lib/data/repositories/guest_repository.dart`

- [ ] Add/modify `getStats()` to return `({int total, int hadir, int tidak, double rate, int todayCount, int thisWeekCount, int uniqueInstansiCount})`
- [ ] `todayCount`: guests with `scannedAt` >= startOfToday (midnight today, timezone-aware)
- [ ] `thisWeekCount`: guests with `scannedAt` >= startOfThisWeek (Monday 00:00, or last 7 days from now)
- [ ] `uniqueInstansiCount`: count distinct `instansi` values (non-null)
- [ ] Use `DateTime.now().day`, `.month`, `.year` for today; `DateTime.now().weekday` for week start
- [ ] All queries use existing drift `scannedAt` column (Int epoch ms)

### Task 2.2: Update statsProvider in providers.dart
**Files to modify:** `lib/core/providers.dart`

- [ ] Change `statsProvider` return type to include `todayCount`, `thisWeekCount`, `uniqueInstansiCount` (latter requires calling `repo.getStatsByInstansi()` or extending `getStats`)
- [ ] Keep watching `filteredGuestCountProvider` for auto-refresh; the new fields are computed from the full filtered list already tracked
- [ ] If uniqueInstansiCount requires extra query: add `ref.watch(statsByInstansiProvider)` logic; keep it lightweight

### Task 2.3: Update StatsScreen to display new metrics
**Files to modify:** `lib/presentation/screens/stats_screen.dart`

- [ ] Add three new summary cards in `_buildSummaryCards`: "Hari Ini", "Minggu Ini", "Total Instansi"
- [ ] Cards show the count with appropriate icons (today: calendar, week: trending up, instansi: grid)
- [ ] Ensure cards respect dark mode / color scheme
- [ ] If `uniqueInstansiCount` from provider is 0 and there's data, compute from `statsByInstansiProvider` inline (or just show "N/A" until data populates)
- [ ] Keep existing cards (total/hadir/tidak/rate/peak hour) unchanged

### Task 2.4: Wire StatsScreen into navigation (no change needed — already in MainNavigationScreen)

---
## Task 3: Filtered CSV Export to More Screen

### Task 3.1: Ensure _exportFiltered works without limit/offset
**Files to modify:** `lib/presentation/screens/home_screen.dart` (already has `_exportFiltered`)

- [ ] Verify `_exportFiltered` reads `filterParamsProvider` and calls `repo.getFiltered(params)` — already does this per code review. The function does NOT pass `limit`/`offset` from the provider; it passes the full filter state. 
- [ ] Check: `getFiltered` in repo applies `limit`/`offset` if provided in `FilterParams`. The existing provider default has `limit: 20, offset: 0`. Need to verify if we want to export *all* filtered or just the first page. For office reception, "export all matching filter" is more useful.
- [ ] If needed, add a new provider `exportFilterParams` or modify `FilterParams` to have `exportLimit` optional; but simplest: keep using existing provider and document that export respects current pagination. Actually, better: modify `_exportFiltered` to override limit to a large number or `null`.

### Task 3.2: Add "Ekspor CSV (Filter)" to MoreScreen
**Files to modify:** `lib/presentation/screens/more_screen.dart`

- [ ] Add a new ListTile under "Data" section (after "Impor CSV")
- [ ] `title: 'Ekspor CSV (Filter)'`, `subtitle: 'Ekspor data tamu sesuai filter aktif'`
- `onTap: () => context.push('/more', extra: {'filterExport': true})` — but MoreScreen doesn't use extras. Instead, we can add a direct call: `ref.read(guestRepositoryProvider).getFiltered(ref.read(filterParamsProvider))` then export CSV.
- [ ] Better: implement a top-level function `_exportFilteredFromMore()` that reads filter params from provider, calls repo, exports, shares. Then `onTap: () => _exportFilteredFromMore(context, ref)`.

### Task 3.3: Implement _exportFilteredFromMore
**Code snippet for more_screen.dart (new function):**

```dart
Future<void> _exportFilteredFromMore(BuildContext context, WidgetRef ref) async {
  final params = ref.read(filterParamsProvider);
  try {
    // Override limit to fetch all: copyWith with limit: null
    final exportParams = params.copyWith(limit: null);
    final guests = await ref
        .read(guestRepositoryProvider)
        .getFiltered(exportParams);
    final csv = exportGuestsToCsv(guests);
    final bytes = Uint8List.fromList(csv.codeUnits);
    await SharePlus.instance.share(
      ShareParams(
        text: 'Data Tamu (Filter Aktif)',
        files: [
          XFile.fromData(
            bytes,
            name: 'tamu_filter_${DateTime.now().toIso8601String().split('T').first}.csv',
          ),
        ],
      ),
    );
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
    );
  }
}
```

- [ ] Replace the old `onTap` for "Ekspor CSV" (which does `repo.getAll()`) to either stay as-is or be updated to also use filtered. The existing MoreScreen `onTap` for CSV currently does `repo.getAll()`. We'll keep that and add a new item for filtered.

### Task 3.4: Verify export works with all filter combos
- [ ] Test: no filter → exports all guests
- [ ] Test: kehadiran=Hadir → exports only hadir
- [ ] Test: date range → exports only within range
- [ ] Test: instansi filter → exports matching instansi only

---
## Task 4: Testing & Verification

### Task 4.1: Add/update unit tests for new stats counts
**Files to modify:** `test/unit_test.dart`

- [ ] Add test `getStats_returnsTodayAndThisWeekAndUniqueInstansi` that inserts 3 guests: 1 scanned today, 2 scanned last week, 1 with instansi "PT A", 1 with null instansi → asserts `todayCount=1`, `thisWeekCount=3`, `uniqueInstansiCount=1`
- [ ] Add test `getFiltered_returnsAllWhenNoLimit` that verifies `getFiltered(params.copyWith(limit: null))` returns full matching set

### Task 4.2: Add/widget tests for KioskScreen
**Files to modify:** `test/widget_test.dart` or new file

- [ ] Write a test that drives `KioskScreen`, simulates a QR decode with valid JSON, asserts that `context.push` was called with `/form` and kiosk extra
- [ ] Test error case: empty raw value → `_showError` called

### Task 4.3: Run verification checklist
- [ ] `flutter analyze --fatal-infos` passes
- [ ] `flutter test --coverage` runs all tests (80/80 currently; new tests should not break)
- [ ] `dart format .` runs without errors
- [ ] Build debug APK: `flutter build apk --debug` — no compile errors

---
## Task 5: Integration & Polish

### Task 5.1: End-to-end flow walkthrough
- [ ] Manually test kiosk: open `/kiosk`, scan valid QR → form pre-filled → save → returns to kiosk
- [ ] Manually test stats: add guests across day boundaries, verify today/this-week counters update
- [ ] Manually test filtered CSV export: apply a filter, export, verify CSV content matches filter

### Task 5.2: Polish kiosk UX
- [ ] Add subtle vibration on successful scan (already in `_onDetect` via `_toggleTorch`? We'll add `HapticFeedback.vibration()` call)
- [ ] Ensure scan overlay respects system UI insets (notch/safe area)
- [ ] Confirm no memory leaks: controller started/stopped properly on lifecycle

### Task 5.3: Documentation update
- [ ] Update `AGENTS.md` with any new routes or provider fields if needed
- [ ] Add brief "How to enable kiosk mode" note for administrators

---
## Success Criteria (Definition of Done)

1. **Kiosk mode** works end-to-end: `/kiosk` route opens full-screen scanner; valid QR auto-navigates to form with pre-filled data; after save, returns to kiosk; haptic+snackbar feedback.
2. **Stats dashboard** shows total, hadir/tidak, attendance rate, peak hour, and new cards: "Hari Ini", "Minggu Ini", "Total Instansi" — auto-refresh when guests added/updated.
3. **Filtered CSV export** from MoreScreen: applies current search/filter/date-range and exports *all* matching guests (no pagination limit).
4. All existing tests pass; no regressions in bulk actions, import/export, or scan flow.
5. `flutter analyze` produces zero infos/warnings; `flutter test` passes 80/80 + new tests.

---
## Execution Choice

**Plan complete and saved to `docs/plans/2026-12-07-reception-kiosk-stats-filter-export.md`. Two execution options:**

1. **Subagent-Driven** — I dispatch a fresh subagent per task (kiosk screen, repo changes, provider, more screen), review between tasks, fast iteration with checkpoints
2. **Inline Execution** — I execute tasks in this session using `executing-plans`, batching with checkpoints

**"Which approach?"**

If Subagent-Driven chosen: REQUIRED SUB-SKILL: use forge-anything:subagent-driven-development
If Inline Execution chosen: REQUIRED SUB-SKILL: use forge-anything:executing-plans
