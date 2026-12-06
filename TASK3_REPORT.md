# Task 3 Report: Filtered CSV Export gap

## Status
DONE

## Files Changed
- `lib/presentation/screens/home_screen.dart` — fixed `_exportFiltered()` to build export params with `limit: null, offset: null` so all filtered rows exported, not just current page.
- `lib/presentation/screens/more_screen.dart` — added `filter_params.dart` import, added "Ekspor CSV (Filter)" ListTile in Data card, added `_exportFilteredCsv()` method.

## Checks Run
- `flutter analyze --fatal-infos` on both changed files: clean, no issues.
- `dart format` applied.

## Commit
`91ddb0f` — fix: filtered CSV export ignores pagination, add export from More screen

## Concerns
None. Existing "Ekspor CSV" (all) unchanged.