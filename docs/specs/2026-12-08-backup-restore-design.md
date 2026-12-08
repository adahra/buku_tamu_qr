# Backup & Restore — Design (ISSUE-009)

## Intent
Event organizer loses device or reinstalls app; guest check-in data must survive. Offline-only app, no cloud. Backup/restore gives manual data portability.

## Goals
- Export all guest data + app settings to one portable JSON file, shared via system share sheet.
- Restore from that file on same or fresh install, replacing local data after explicit confirmation.
- Detect app version change and prompt user to back up once (non-blocking).

## Non-goals
- No cloud sync, no auto-upload, no scheduled backup.
- No encryption of backup file (QR payloads already encrypted separately; backup is user-controlled file).
- No merge/partial restore; restore is full replace.

## Anti-goals
- Silent overwrite without confirmation.
- Corrupting live DB on bad/partial backup file.
- Adding new dependencies.

## Constraints
- Stack: Flutter/Dart, Drift v4, Riverpod, share_plus, file_picker, path_provider (all already in pubspec).
- DB path: `<ApplicationDocumentsDirectory>/guests.db` (see `app_database.dart`). NativeDatabase may hold WAL; do not copy raw DB file while open.
- Existing pattern: export/share via `share_plus` + `XFile.fromData`; import via `file_picker`.
- AGENTS.md: repo logic in repository/service, no business logic in widget build.

## Approaches

### A. Raw SQLite file copy + zip (rejected)
Copy `guests.db` (+ wal/shm) into zip with config JSON. Matches "exports SQLite" literally. Risks: DB lock/WAL inconsistency while open, schema migration mismatch on restore across versions, needs `archive` dep, Android scoped-storage friction for direct Downloads write. Rejected: highest data-loss risk, new dep.

### B. Logical JSON snapshot (chosen)
Single JSON file `backup_hadir_<yyyy-mm-dd_HHmmss>.json` containing metadata + `guests` rows + `app_settings` rows. Restore: validate structure/version, then transactional delete-all + insert-all inside open DB. No new deps, safe with open DB, testable, schema-forward (uses Drift models). Trade-off: not a byte-identical SQLite file; format is app-owned (versioned).

### C. CSV + settings JSON (rejected)
Reuse CSV exporter + separate settings. Loses `customFields` fidelity/typing risk, two files, harder restore UX. Rejected: fragile round-trip.

## Chosen design (B)

### Backup format (v1)
```json
{
  "format": "hadir_backup",
  "formatVersion": 1,
  "appVersion": "1.0.0+1",
  "exportedAt": "2026-12-08T10:00:00.000Z",
  "schemaVersion": 4,
  "guests": [
    {
      "qrPayload": "...",
      "nama": "...",
      "instansi": null,
      "noMeja": null,
      "kehadiran": true,
      "scannedAt": 1733644800000,
      "createdAt": 1733644800000,
      "customFields": "{}"
    }
  ],
  "appSettings": [
    {"key": "app_pin", "value": "123456"}
  ]
}
```
Notes: `id` omitted (auto-increment regenerated on restore). `qrPayload` unique preserved by insert; duplicates in file rejected as invalid backup.

### Components

1. **`lib/core/utils/backup_service.dart`** (new, pure Dart + Drift types)
   - `buildBackupJson({required String appVersion, required int schemaVersion, required List<Guest> guests, required List<AppSetting> settings}) -> String`
   - `parseBackupJson(String json) -> BackupPayload` (validates `format`, `formatVersion==1`, required keys, row shapes; throws `FormatException` on invalid).
   - `BackupPayload` data class: guests/settings/maps + metadata.

2. **`GuestRepository`** (extend)
   - `getAllGuestRows()` / `getAllSettingsRows()` for backup (or reuse existing selects).
   - `restoreFromBackup(BackupPayload payload)` runs in `db.transaction()`: delete all guests, delete all settings, insert settings, insert guests (companions without id). Returns counts.

3. **`FileService`** unchanged (bytes read/write already enough). File pick uses `file_picker` in UI like import.

4. **UI — `MoreScreen`** (Data section)
   - "Backup Data" tile → builds JSON, shares `backup_hadir_<ts>.json` via share sheet.
   - "Restore Data" tile → confirms ("ganti semua data?"), picks `.json`, parses+validates, calls restore, invalidates providers, snackbar result. On invalid file: error snackbar, no data touched.

5. **Auto-backup prompt on version change**
   - Constant `kAppVersion = '1.0.0+1'` in `lib/core/constants/app_info.dart` (single source for help/feedback too).
   - On `HomeScreen` first build (post-frame, once per session flag), read `app_version_seen` from AppSettings via repo/provider. If missing or different: show dialog "Versi app berubah. Backup data sekarang?" [Nanti] [Backup]. On Backup run backup flow. Then save `app_version_seen = kAppVersion`.
   - No SharedPreferences dep; uses existing AppSettings table.

### Error handling / safety
- Restore validates before any delete. Transaction means wipe+insert atomic; on exception Drift rolls back.
- Invalid JSON / wrong format / missing keys → `FormatException` → UI shows error, DB untouched.
- Duplicate `qrPayload` inside backup file → validation error (prevents silent corruption).
- Restore closes no DB connection; provider stays valid.
- After restore: `ref.invalidateGuestLists()` + invalidate stats/pin provider.

### Testing
- Unit: `buildBackupJson`/`parseBackupJson` round-trip; rejects bad format/version/missing keys/duplicate qrPayload; handles null fields and customFields.
- Unit (repository, in-memory Drift): restore replaces data and settings; invalid payload does not mutate (validate-before-write).
- Widget: More screen shows Backup/Restore tiles (smoke).
- No new integration test required.

## Migration / rollout
- No schema change. `formatVersion` allows future evolution.
- Backup file is new stored format owned by app; versioned.

## Open calls (maker)
- Backup includes `app_pin` setting (restores PIN too) — consistent with "recovers all... config". User can change PIN after restore.
- File extension `.json` (not `.zip`) because format is JSON; share sheet still works. Acceptance text mentions zip but B was explicitly chosen; design records this deviation.
- 'Events' in acceptance maps to all guest records (no separate event entity yet); restoring guests+settings satisfies 'all data' for current schema.
- Auto-backup prompt shown once per version change on Home screen post-frame; dismissing saves 'app_version_seen' so it does not nag every launch. (Manual backup still available.)
