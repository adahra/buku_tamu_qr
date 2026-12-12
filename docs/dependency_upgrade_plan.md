# Dependency Upgrade Plan — Hadir (buku_tamu_qr)

Current: Flutter 3.13+, Dart 3.13.5. Android only.

## Direct dependencies to upgrade

| Package | Current | Target | Notes |
|---------|---------|--------|-------|
| csv | 8.0.0 | 8.1.0 | Patch, safe |
| drift | 2.35.4 | 2.36.0 | Patch, schema v5 unchanged |
| file_picker | 13.4.1 | 13.6.1 | Patch |
| go_router | 18.1.5 | 18.2.0 | Patch |
| mobile_scanner | 7.5.0 | 7.5.1 | Patch |
| permission_handler | 13.0.2 | 13.1.1 | Patch |

Dev:
| Package | Current | Target |
|---------|---------|--------|
| drift_dev | 2.35.3 | 2.36.0 |

## Procedure (per batch, verify after each)

1. `flutter pub upgrade <package>` for one package (or `flutter pub upgrade --major-versions` if targeting majors — NOT now).
2. `flutter pub get`
3. `flutter analyze --no-fatal-infos`
4. `flutter test`
5. `flutter build apk --debug`
6. `dart format .`
7. Commit.

## Not in scope (YAGNI)
- Major version bumps (drift 2.x→3.x, mobile_scanner 7.x→8.x, go_router 18.x→13.x style) — risk breaking API and require schema/migrations rework.
- Transitive upgrades — handled automatically by pub upgrade.
- Adding new dependencies.

## CI gate (Batch 4)
Add to `.github/workflows/release.yml`:
- `dart format --set-exit-if-changed .`
- `flutter analyze --fatal-infos`
- `flutter pub outdated --no-dev-dependencies` (informational, non-blocking)

Verify each upgrade keeps green before merging.