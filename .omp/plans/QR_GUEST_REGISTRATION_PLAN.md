# QR Guest Registration — Implementation Plan

## Context
Build Flutter Android app for guest registration via QR scan. Form fields: **Nama, Instansi, No. Meja**. QR contains JSON (pre-fills form). Local SQLite storage (offline-first). Features: history list, duplicate check. No backend sync.

## Approach

### 1. Add Dependencies (`pubspec.yaml`)
- `mobile_scanner: ^5.0.0` — QR/camera scanning
- `drift: ^2.18.0` + `sqlite3_flutter_libs: ^0.5.0` — type-safe SQLite
- `path_provider: ^2.1.0` — DB path
- `flutter_hooks: ^0.20.0` — optional, for form state
- `intl: ^0.19.0` — date formatting
- Dev: `drift_dev: ^2.18.0`, `build_runner: ^2.4.0`

### 2. Android Permissions (`android/app/src/main/AndroidManifest.xml`)
```xml
<uses-permission android:name="android.permission.CAMERA" />
<uses-feature android:name="android.hardware.camera" android:required="true" />
<uses-feature android:name="android.hardware.camera.autofocus" android:required="false" />
```

### 3. Database Schema (`lib/data/database/app_database.dart`)
```dart
// Drift table: guests
// id (PK), qr_payload (TEXT UNIQUE), nama, instansi, no_meja, scanned_at (INTEGER epoch ms), created_at
// Index on scanned_at DESC for history list
```

### 4. QR Payload Model (`lib/domain/models/qr_payload.dart`)
```dart
class QrPayload {
  final String id;        // required, used for duplicate check
  final String? nama;
  final String? instansi;
  final String? noMeja;
  // fromJson / toJson
}
```

### 5. Repository (`lib/data/repositories/guest_repository.dart`)
- `Future<Guest> upsertFromQr(QrPayload payload)` — insert or return existing (on qr_payload unique conflict)
- `Future<List<Guest>> getAll({int limit, int offset})` — history paginated
- `Future<int> count()` — total

### 6. Screens & Navigation
| Route | File | Purpose |
|-------|------|---------|
| `/` | `lib/presentation/screens/home_screen.dart` | List tamu (ListView), FAB → Scanner |
| `/scan` | `lib/presentation/screens/scan_screen.dart` | Camera view, MobileScanner, onDetect → parse JSON → push `/form` |
| `/form` | `lib/presentation/screens/form_screen.dart` | Pre-filled form (nama, instansi, no_meja), validate, save → pop to home |

Use `go_router: ^14.0.0` for declarative routing.

### 7. State Management
- `Riverpod` (or `flutter_riverpod: ^2.5.0`) for DI: database, repository, notifiers
- `AsyncValue` for scan result, form submission

### 8. Form Validation
- `nama`: required, min 2 chars
- `instansi`: optional
- `no_meja`: optional, numeric only

### 9. Duplicate Handling
- DB unique constraint on `qr_payload` (raw JSON string)
- On conflict: return existing `Guest`, show snackbar "Tamu sudah terdaftar", navigate to history

### 10. UI Components
- `GuestTile` — list item: nama, instansi, no_meja, waktu scan
- `ScanOverlay` — camera preview with corner brackets
- `ResponsiveForm` — Column with TextFormFields, save button

### 11. Tests
- Unit: `QrPayload.fromJson` (valid, missing fields, malformed)
- Unit: `GuestRepository.upsertFromQr` (insert, duplicate returns existing)
- Widget: `FormScreen` validation + submit
- Widget: `HomeScreen` shows list, FAB navigates
- Integration: scan → form → save → appears in list (golden or `integration_test`)

## Critical Files & Anchors
| File | Symbol/Region | Reason |
|------|---------------|--------|
| `pubspec.yaml` | dependencies | All new deps declared here |
| `android/app/src/main/AndroidManifest.xml` | `<manifest>` | Camera permission |
| `lib/data/database/app_database.dart` | `Guests` table | Schema & migrations |
| `lib/domain/models/qr_payload.dart` | `fromJson` | Parses QR JSON |
| `lib/presentation/screens/scan_screen.dart` | `MobileScanner` widget | Scan logic, navigation |
| `lib/presentation/screens/form_screen.dart` | `FormScreen` | Form validation, save |
| `lib/presentation/screens/home_screen.dart` | `HomeScreen` | List + FAB |

## Verification
```bash
# 1. Install deps
flutter pub get
flutter pub run build_runner build --delete-conflicting-outputs

# 2. Static analysis
flutter analyze

# 3. Unit tests
flutter test test/unit/

# 4. Widget tests
flutter test test/widget/

# 5. Run on device/emulator
flutter run
# Manual: scan QR with JSON: {"id":"TAMU-001","nama":"Budi","instansi":"PT ABC","noMeja":"5"}
# Verify: form pre-filled, save → appears in home list, second scan shows duplicate toast
```

## Assumptions & Contingencies
| Assumption | If False → Fallback |
|------------|---------------------|
| QR always valid JSON with `id` | Show error dialog "QR tidak valid", stay on scanner |
| Camera permission granted | Request via `permission_handler`, deny → show rationale, open settings |
| Drift codegen works | Run `build_runner` manually; if fails, check `part` imports |
| Android minSdk ≥ 21 | Already satisfied by Flutter default |

## Step Order (Build Tree)
1. `pubspec.yaml` + `build_runner` setup
2. AndroidManifest permission
3. Drift database + model + repository
4. QR payload model + parser
5. `go_router` config + 3 screens (home, scan, form)
6. Riverpod providers (db, repo, notifiers)
7. UI polish: list, form validation, snackbar/toast
8. Tests (unit → widget → integration)
9. `flutter analyze` + `flutter test` pass