# Backup & Restore Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Export all guests + app settings to a JSON file and restore them safely on the same or a fresh install.

**Architecture:** Pure encode/parse in `backup_service.dart`; transactional replace in `GuestRepository.restoreFromBackup`; UI in MoreScreen shares/picks files using existing `share_plus`/`file_picker`; version-change prompt stores `app_version_seen` in the existing `AppSettings` key/value table (no migration, no new dependency).

**Tech Stack:** Flutter, Dart 3, Drift v4, Riverpod, share_plus, file_picker.

**Spec:** `docs/specs/2026-12-08-backup-restore-design.md`

## Global Constraints
- No new dependencies.
- Backup format: `format: "hadir_backup"`, `formatVersion: 1`.
- Restore replaces ALL guests + settings after explicit confirmation.
- Validate fully before any delete; wipe+insert runs in one Drift transaction.
- No schema change; no `SharedPreferences`.

## Review Focus
- Bad/partial JSON must never mutate the DB (validate before write).
- Duplicate `qrPayload` inside a backup file must be rejected.
- Null optional fields (`instansi`, `noMeja`, `kehadiran`) round-trip exactly.
- `customFields` string preserved verbatim.
- Restore on fresh install (empty DB) works; providers refresh after restore.

---

### Task 1: Backup encode/parse service
**Review:** per-task — data migration or persisted format
**Files:**
- Create: `lib/core/utils/backup_service.dart`
- Test: `test/backup_service_test.dart`
**Interfaces:**
- Produces: `String buildBackupJson({required String appVersion, required int schemaVersion, required List<Guest> guests, required List<AppSetting> settings})`, `BackupPayload parseBackupJson(String json)`, class `BackupPayload { List<Guest> guests; List<AppSetting> settings; }`.

- [ ] Step 1: failing tests — round-trip; reject wrong `format`/`formatVersion`; reject duplicate `qrPayload`; preserve nulls/customFields.
- [ ] Step 2: run test, expect fail.
- [ ] Step 3: implement `backup_service.dart`.
- [ ] Step 4: run test, expect pass.
- [ ] Step 5: commit.

### Task 2: Repository restore + row export
**Review:** per-task — data migration or persisted format
**Files:**
- Modify: `lib/data/repositories/guest_repository.dart`
- Test: `test/repository_test.dart` (new group)
**Interfaces:**
- Consumes: `BackupPayload` from Task 1.
- Produces: `Future<List<GuestRow>> getAllGuestRows()`, `Future<List<AppSettingRow>> getAllSettingRows()`, `Future<void> restoreFromBackup(BackupPayload payload)`, `Future<String?> getSetting(String key)`, `Future<void> setSetting(String key, String value)` (Drift-generated `Guest`/`AppSetting` data classes).
- Test: empty DB restore in memory; invalid payload does not mutate.

- [ ] Steps: failing restore tests → implement transaction → verify → commit.

### Task 3: MoreScreen backup/restore UI
**Files:**
- Modify: `lib/presentation/screens/more_screen.dart`
- Create: `lib/presentation/widgets/backup_restore_card.dart` (or inline tiles)
- Test: widget smoke in `test/widget_test.dart`
**Interfaces:** Consumes repo methods (Task 2) + `buildBackupJson`/`parseBackupJson` (Task 1).
- [ ] Steps: tiles "Backup Data" (share JSON) + "Restore Data" (confirm → pick → parse → restore → invalidate) → smoke test → commit.

### Task 4: Version-change backup prompt
**Files:**
- Modify: `lib/presentation/screens/home_screen.dart`
- Create: `lib/core/constants/app_info.dart` (`const kAppVersion`)
- Test: unit for `shouldPromptBackup(seenVersion, currentVersion)` helper.
**Interfaces:** `bool shouldPromptBackup(String? seen, String current)`.
- [ ] Steps: helper test → dialog post-frame once/session → save `app_version_seen` → commit.

### Task 5: Docs + launch checkbox
**Files:**
- Modify: `LAUNCH_ISSUES.md`
- [ ] Steps: tick ISSUE-009 items; run analyze + full tests; commit.
