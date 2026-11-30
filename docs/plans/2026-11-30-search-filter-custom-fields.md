# Search/Filter + Pagination + Custom Fields Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add search/filter with pagination to guest list, and dynamic custom fields configurable by admin, stored as JSON in SQLite.

**Architecture:** Server-side filtering via Drift SQL; offset pagination with Riverpod `FutureProvider.family`; JSON column for custom fields with admin config in SharedPreferences; dynamic form rendering.

**Tech Stack:** Flutter 3.13+, Dart 3, Drift 2.x, Riverpod 2.x, go_router, SharedPreferences, build_runner.

**Spec:** `docs/specs/2026-11-30-search-filter-custom-fields-design.md`

## Global Constraints

- Null-safety mandatory; `flutter_lints` strict; `dart format .` before commit
- Imports order: `dart:*`, `package:flutter/*`, `package:<pub_deps>`, `package:registrasi_tamu/*`
- Widgets: `const` constructors, `ConsumerWidget`/`ConsumerStatefulWidget` for Riverpod
- Database: schema in `app_database.dart` only; never edit `.g.dart` manually
- Repository: single class per aggregate; async methods return domain models
- State: providers in `core/providers.dart` only; `ref.watch` in build, `ref.read` in callbacks
- Routing: routes in `app_router.dart` only; data via `state.extra` (Map)
- Error handling: `try/catch` in repo/UI actions; `AsyncValue.when` in UI; snackbar for user errors

## Review Focus

1. **Data migration v1→v2** — `ALTER TABLE` must preserve all existing guests; `customFields` defaults to `{}`
2. **JSON column size** — `customFields` must not exceed 10KB per row; validate in repository
3. **Search performance** — 1000 guests, search + filter <200ms; requires index on `scannedAt` and possibly `nama`
4. **Form validation** — custom field required/type validation must match config; invalid input blocks save
5. **CSV round-trip** — export `cf_*` columns, import back to `customFields` map without data loss

---

### Task 1: Database Migration & Schema (v1→v2)

**Review:** per-task — data migration

**Files:**
- Modify: `lib/data/database/app_database.dart:24-33`
- Modify: `lib/data/database/app_database.dart:9-17` (add column)
- Test: `test/database_migration_test.dart` (new)

**Interfaces:**
- Produces: `AppDatabase` schema v2 with `customFields` column; migration logic in `onUpgrade`

- [ ] **Step 1: Write failing migration test**

```dart
// test/database_migration_test.dart
test('migration v1->v2 adds customFields column with default empty JSON', () async {
  // Create v1 database, insert guest, upgrade to v2, verify column exists and default
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/database_migration_test.dart`
Expected: FAIL — column missing or migration not implemented

- [ ] **Step 3: Implement schema change & migration in `app_database.dart`**

```dart
// In Guests table:
TextColumn get customFields => text().nullable().customConstraint("DEFAULT '{}'")();

// In AppDatabase:
@override
int get schemaVersion => 2;

@override
MigrationStrategy get migration => MigrationStrategy(
  onCreate: (m) => m.createAll(),
  onUpgrade: (m, from, to) async {
    if (from < 2) {
      await m.addColumn(guests, guests.customFields);
    }
  },
);
```

- [ ] **Step 4: Run build_runner**

Run: `flutter pub run build_runner build --delete-conflicting-outputs`

- [ ] **Step 5: Run test to verify it passes**

Run: `flutter test test/database_migration_test.dart`
Expected: PASS

- [ ] **Step 6: Commit**

```bash
git add lib/data/database/app_database.dart lib/data/database/app_database.g.dart test/database_migration_test.dart
git commit -m "feat(db): add customFields column with v1->v2 migration"
```

---

### Task 2: Domain Models — GuestModel & QrPayload Custom Fields

**Files:**
- Modify: `lib/domain/models/guest.dart`
- Modify: `lib/domain/models/qr_payload.dart`
- Test: `test/unit_test.dart` (extend existing)

**Interfaces:**
- Consumes: `Guests` row with `customFields` column
- Produces: `GuestModel.customFields` (Map<String, dynamic>), `QrPayload.customFields` (optional)

- [ ] **Step 1: Write failing tests**

```dart
// test/unit_test.dart
test('GuestModel.fromDrift parses customFields JSON', () { ... });
test('QrPayload.toJson includes customFields when non-empty', () { ... });
test('QrPayload.fromJson parses customFields from QR', () { ... });
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/unit_test.dart`
Expected: FAIL

- [ ] **Step 3: Implement `GuestModel.customFields` & `QrPayload.customFields`**

```dart
// guest.dart
final Map<String, dynamic> customFields;
factory GuestModel.fromDrift(GuestsRow row) => GuestModel(
  // ... existing
  customFields: row.customFields != null && row.customFields!.isNotEmpty
      ? jsonDecode(row.customFields!) as Map<String, dynamic>
      : {},
);

// qr_payload.dart
final Map<String, dynamic>? customFields;
QrPayload({..., this.customFields});
String toJson() => jsonEncode({..., if (customFields != null && customFields!.isNotEmpty) 'customFields': customFields});
factory QrPayload.fromJson(String s) => QrPayload(..., customFields: jsonDecode(decrypted)['customFields'] as Map<String, dynamic>?);
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/unit_test.dart`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add lib/domain/models/guest.dart lib/domain/models/qr_payload.dart test/unit_test.dart
git commit -m "feat(model): add customFields to GuestModel and QrPayload"
```

---

### Task 3: Repository — Filtered Queries & Pagination

**Review:** per-task — search performance

**Files:**
- Modify: `lib/data/repositories/guest_repository.dart`
- Test: `test/repository_test.dart` (new)

**Interfaces:**
- Consumes: `FilterParams` (new class), `AppDatabase`
- Produces: `Future<List<GuestModel>> getFiltered(...)`, `Future<int> countFiltered(...)`

- [ ] **Step 1: Write failing tests**

```dart
// test/repository_test.dart
test('getFiltered with searchQuery returns matching guests', () { ... });
test('getFiltered with kehadiranFilter returns only attended', () { ... });
test('getFiltered with dateRange returns guests in range', () { ... });
test('getFiltered with pagination returns correct page', () { ... });
test('countFiltered matches getFiltered count', () { ... });
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/repository_test.dart`
Expected: FAIL

- [ ] **Step 3: Implement `FilterParams` class & repository methods**

```dart
// guest_repository.dart (or new file core/models/filter_params.dart)
class FilterParams {
  final String? searchQuery;
  final bool? kehadiranFilter; // null=all, true=attended, false=not attended
  final DateTimeRange? dateRange;
  final String? noMejaFilter;
  final int limit;
  final int offset;
  const FilterParams({this.searchQuery, this.kehadiranFilter, this.dateRange, this.noMejaFilter, this.limit = 50, this.offset = 0});
}

// In GuestRepository:
Future<List<GuestModel>> getFiltered(FilterParams params) async {
  var query = _db.select(_db.guests)..orderBy([(t) => OrderingTerm.desc(t.scannedAt)]);
  
  if (params.searchQuery != null && params.searchQuery!.isNotEmpty) {
    final q = '%${params.searchQuery!.toLowerCase()}%';
    query = query..where((t) => t.nama.lowerCase().like(q) | t.instansi.lowerCase().like(q));
  }
  if (params.kehadiranFilter != null) {
    query = query..where((t) => (t.qrPayload.like('%\"kehadiran\":${params.kehadiranFilter}%')));
  }
  if (params.dateRange != null) {
    final start = params.dateRange!.start.millisecondsSinceEpoch;
    final end = params.dateRange!.end.millisecondsSinceEpoch;
    query = query..where((t) => t.scannedAt.isBetweenValues(start, end));
  }
  if (params.noMejaFilter != null && params.noMejaFilter!.isNotEmpty) {
    query = query..where((t) => t.noMeja.equals(params.noMejaFilter!));
  }
  
  query = query..limit(params.limit, offset: params.offset);
  final rows = await query.get();
  return rows.map(GuestModel.fromDrift).toList();
}

Future<int> countFiltered(FilterParams params) async { ... similar where clauses ... }
```

- [ ] **Step 4: Run build_runner if needed**

Run: `flutter pub run build_runner build --delete-conflicting-outputs`

- [ ] **Step 5: Run tests to verify they pass**

Run: `flutter test test/repository_test.dart`
Expected: PASS

- [ ] **Step 6: Commit**

```bash
git add lib/data/repositories/guest_repository.dart lib/core/models/filter_params.dart test/repository_test.dart
git commit -m "feat(repo): add getFiltered and countFiltered with pagination"
```

---

### Task 4: Providers — Filter State & Paginated List

**Files:**
- Modify: `lib/core/providers.dart`
- Test: `test/providers_test.dart` (new)

**Interfaces:**
- Consumes: `FilterParams`, `GuestRepository`
- Produces: `filterParamsProvider` (StateProvider), `filteredGuestListProvider` (FutureProvider.family), `filteredGuestCountProvider` (FutureProvider.family)

- [ ] **Step 1: Write failing tests**

```dart
// test/providers_test.dart
test('filteredGuestListProvider returns first page with default filter', () { ... });
test('filteredGuestListProvider updates when filterParams changes', () { ... });
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/providers_test.dart`
Expected: FAIL

- [ ] **Step 3: Implement providers**

```dart
// providers.dart
class FilterParams { ... } // move here or import

final filterParamsProvider = StateProvider<FilterParams>((ref) => const FilterParams());

final filteredGuestListProvider = FutureProvider.family<List<GuestModel>, FilterParams>((ref, params) {
  final repo = ref.watch(guestRepositoryProvider);
  return repo.getFiltered(params);
});

final filteredGuestCountProvider = FutureProvider.family<int, FilterParams>((ref, params) {
  final repo = ref.watch(guestRepositoryProvider);
  return repo.countFiltered(params);
});

// Keep old guestListProvider for backward compat (delegate to filtered with default params)
final guestListProvider = FutureProvider<List<GuestModel>>((ref) {
  return ref.watch(filteredGuestListProvider(const FilterParams()).future);
});
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/providers_test.dart`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add lib/core/providers.dart test/providers_test.dart
git commit -m "feat(providers): add filterParamsProvider and paginated filteredGuestListProvider"
```

---

### Task 5: HomeScreen — Search Bar, Filter Chips, Infinite Scroll

**Files:**
- Modify: `lib/presentation/screens/home_screen.dart`
- Test: `test/widget_test.dart` (extend existing)

**Interfaces:**
- Consumes: `filterParamsProvider`, `filteredGuestListProvider`, `filteredGuestCountProvider`
- Produces: Search UI, filter bottom sheet, paginated ListView

- [ ] **Step 1: Write failing widget tests**

```dart
// test/widget_test.dart
testWidgets('HomeScreen shows search field in AppBar', (tester) { ... });
testWidgets('HomeScreen filter button opens bottom sheet with chips', (tester) { ... });
testWidgets('HomeScreen loads next page on scroll', (tester) { ... });
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/widget_test.dart`
Expected: FAIL

- [ ] **Step 3: Implement HomeScreen changes**

Key changes:
- `AppBar`: `title` → `TextField` for search (expands on tap), `actions` → filter `IconButton`
- Filter bottom sheet: `FilterChip` for kehadiran (All/Attended/Not Attended), `DateRangePicker`, `TextField` for noMeja
- `body`: `Consumer` watching `filteredGuestListProvider(filterParams)`; `ListView.builder` with `itemCount = guests.length + 1` (last item = loading indicator)
- `NotificationListener<ScrollNotification>` on `ScrollMetrics.maxScrollExtent - pixels < 200` → `ref.read(filterParamsProvider.notifier).state = params.copyWith(offset: params.offset + params.limit)`

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/widget_test.dart`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add lib/presentation/screens/home_screen.dart test/widget_test.dart
git commit -m "feat(ui): add search, filter chips, and infinite scroll to HomeScreen"
```

---

### Task 6: Custom Field Config — Model, Storage, Admin Screen

**Files:**
- Create: `lib/domain/models/custom_field_config.dart`
- Create: `lib/core/providers/custom_field_config_provider.dart`
- Create: `lib/presentation/screens/admin_custom_fields_screen.dart`
- Modify: `lib/core/router/app_router.dart` (add route)
- Test: `test/custom_field_config_test.dart` (new)

**Interfaces:**
- Produces: `CustomFieldConfig` model, `customFieldConfigProvider` (StateNotifierProvider), admin screen at `/admin/custom-fields`

- [ ] **Step 1: Write failing tests**

```dart
// test/custom_field_config_test.dart
test('CustomFieldConfig fromJson/toJson round-trips', () { ... });
test('customFieldConfigProvider loads from SharedPreferences', () { ... });
test('customFieldConfigProvider saves to SharedPreferences', () { ... });
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/custom_field_config_test.dart`
Expected: FAIL

- [ ] **Step 3: Implement model & provider**

```dart
// custom_field_config.dart
enum CustomFieldType { text, email, number, select, multiselect, date, boolean }
class CustomFieldConfig {
  final String key;
  final String label;
  final CustomFieldType type;
  final bool required;
  final List<String> options; // for select/multiselect
  const CustomFieldConfig({required this.key, required this.label, required this.type, this.required = false, this.options = const []});
  Map<String, dynamic> toJson() => {...};
  factory CustomFieldConfig.fromJson(Map<String, dynamic> json) => CustomFieldConfig(...);
}

// custom_field_config_provider.dart
class CustomFieldConfigNotifier extends StateNotifier<List<CustomFieldConfig>> {
  CustomFieldConfigNotifier() : super([]) { _load(); }
  Future<void> _load() async { final prefs = await SharedPreferences.getInstance(); ... }
  Future<void> _save() async { final prefs = await SharedPreferences.getInstance(); ... }
  void add(CustomFieldConfig c) { state = [...state, c]; _save(); }
  void update(int index, CustomFieldConfig c) { state = [...state..[index] = c]; _save(); }
  void remove(int index) { state = [...state..removeAt(index)]; _save(); }
  void reorder(int oldIndex, int newIndex) { ... }
}
final customFieldConfigProvider = StateNotifierProvider<CustomFieldConfigNotifier, List<CustomFieldConfig>>((ref) => CustomFieldConfigNotifier());
```

- [ ] **Step 4: Implement admin screen**

```dart
// admin_custom_fields_screen.dart
// ReorderableListView of configs
// Trailing: edit/delete icons
// FAB: add new field dialog (key, label, type, required, options)
// Long-press app title 3× → context.push('/admin/custom-fields')
```

- [ ] **Step 5: Add route in `app_router.dart`**

```dart
GoRoute(path: '/admin/custom-fields', builder: (_, __) => const AdminCustomFieldsScreen()),
```

- [ ] **Step 6: Run tests to verify they pass**

Run: `flutter test test/custom_field_config_test.dart`
Expected: PASS

- [ ] **Step 7: Commit**

```bash
git add lib/domain/models/custom_field_config.dart lib/core/providers/custom_field_config_provider.dart lib/presentation/screens/admin_custom_fields_screen.dart lib/core/router/app_router.dart test/custom_field_config_test.dart
git commit -m "feat(config): add CustomFieldConfig model, provider, and admin screen"
```

---

### Task 7: FormScreen — Dynamic Custom Fields Rendering & Validation

**Files:**
- Modify: `lib/presentation/screens/form_screen.dart`
- Test: `test/form_screen_custom_fields_test.dart` (new)

**Interfaces:**
- Consumes: `customFieldConfigProvider`, `QrPayload.customFields`
- Produces: Dynamic form fields, validation, save merges into `customFields` JSON

- [ ] **Step 1: Write failing tests**

```dart
// test/form_screen_custom_fields_test.dart
testWidgets('FormScreen renders custom fields from config', (tester) { ... });
testWidgets('FormScreen validates required custom fields', (tester) { ... });
testWidgets('FormScreen pre-fills custom fields from QR payload', (tester) { ... });
testWidgets('FormScreen saves custom fields to GuestModel', (tester) { ... });
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/form_screen_custom_fields_test.dart`
Expected: FAIL

- [ ] **Step 3: Implement dynamic form rendering**

```dart
// form_screen.dart
// In build(): watch customFieldConfigProvider
// After fixed fields, map configs to form fields:
List<Widget> _buildCustomFields() => configs.map((config) {
  switch (config.type) {
    case CustomFieldType.text: return TextFormField(...);
    case CustomFieldType.email: return TextFormField(keyboardType: TextInputType.emailAddress, validator: emailValidator);
    case CustomFieldType.number: return TextFormField(keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly]);
    case CustomFieldType.select: return DropdownButtonFormField<String>(items: config.options.map((o) => DropdownMenuItem(value: o, child: Text(o))).toList(), ...);
    case CustomFieldType.multiselect: return MultiSelectChipField(options: config.options, ...); // custom widget or package
    case CustomFieldType.date: return TextFormField(readOnly: true, onTap: () => showDatePicker(...), ...);
    case CustomFieldType.boolean: return SwitchListTile(...);
  }
}).toList();

// Validation: required fields checked in _save()
// Save: collect values into Map<String, dynamic> customFields, pass to QrPayload or repository
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/form_screen_custom_fields_test.dart`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add lib/presentation/screens/form_screen.dart test/form_screen_custom_fields_test.dart
git commit -m "feat(form): dynamic custom fields rendering, validation, and save"
```

---

### Task 8: Repository — Save Custom Fields on Upsert

**Files:**
- Modify: `lib/data/repositories/guest_repository.dart`
- Test: extend `test/repository_test.dart`

**Interfaces:**
- Consumes: `QrPayload.customFields`
- Produces: `upsertFromQr` writes `customFields` JSON to DB

- [ ] **Step 1: Write failing tests**

```dart
// test/repository_test.dart
test('upsertFromQr saves customFields to database', () { ... });
test('upsertFromQr updates customFields on duplicate', () { ... });
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/repository_test.dart`
Expected: FAIL

- [ ] **Step 3: Implement customFields in upsert**

```dart
// guest_repository.dart
Future<({GuestModel guest, bool isDuplicate})> upsertFromQr(QrPayload payload) async {
  // ... existing code
  final customFieldsJson = payload.customFields != null && payload.customFields!.isNotEmpty
      ? jsonEncode(payload.customFields)
      : '{}';
  
  // In insert/update companion:
  customFields: Value(customFieldsJson),
  // ...
}
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/repository_test.dart`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add lib/data/repositories/guest_repository.dart test/repository_test.dart
git commit -m "feat(repo): persist customFields on upsertFromQr"
```

---

### Task 9: CSV Export/Import — Custom Fields Support

**Files:**
- Modify: `lib/core/utils/csv_exporter.dart`
- Modify: `lib/presentation/screens/import_screen.dart`
- Test: `test/csv_custom_fields_test.dart` (new)

**Interfaces:**
- Consumes: `GuestModel.customFields`, `CustomFieldConfig`
- Produces: CSV with `cf_<key>` columns; import parses `cf_*` back to map

- [ ] **Step 1: Write failing tests**

```dart
// test/csv_custom_fields_test.dart
test('exportGuestsToCsv includes cf_ columns for custom fields', () { ... });
test('importScreen parses cf_ columns into customFields map', () { ... });
test('CSV round-trip preserves custom fields', () { ... });
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/csv_custom_fields_test.dart`
Expected: FAIL

- [ ] **Step 3: Implement CSV export with custom fields**

```dart
// csv_exporter.dart
String exportGuestsToCsv(List<GuestModel> guests, List<CustomFieldConfig> configs) {
  final headers = ['id', 'nama', 'instansi', 'no_meja', 'scanned_at', ...configs.map((c) => 'cf_${c.key}')];
  final rows = guests.map((g) => [
    g.id, g.nama, g.instansi ?? '', g.noMeja ?? '', g.scannedAt.toIso8601String(),
    ...configs.map((c) => g.customFields[c.key]?.toString() ?? ''),
  ]).toList();
  return const ListToCsvConverter().convert([headers, ...rows]);
}
```

- [ ] **Step 4: Implement CSV import parsing**

```dart
// import_screen.dart _parseCsv()
// Detect headers starting with 'cf_', collect into customFields map
```

- [ ] **Step 5: Run tests to verify they pass**

Run: `flutter test test/csv_custom_fields_test.dart`
Expected: PASS

- [ ] **Step 6: Commit**

```bash
git add lib/core/utils/csv_exporter.dart lib/presentation/screens/import_screen.dart test/csv_custom_fields_test.dart
git commit -m "feat(csv): export/import custom fields as cf_ columns"
```

---

### Task 10: QR & PDF — Custom Fields in Payload & Export

**Files:**
- Modify: `lib/domain/models/qr_payload.dart` (already done in Task 2)
- Modify: `lib/core/utils/qr_pdf_exporter.dart`
- Test: `test/qr_pdf_custom_fields_test.dart` (new)

**Interfaces:**
- Consumes: `QrPayload.customFields`, `CustomFieldConfig`
- Produces: QR JSON includes customFields; PDF shows key-value lines

- [ ] **Step 1: Write failing tests**

```dart
// test/qr_pdf_custom_fields_test.dart
test('QrPayload.toQrString includes customFields when present', () { ... });
test('qrPdfExporter renders custom fields on each card', () { ... });
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/qr_pdf_custom_fields_test.dart`
Expected: FAIL

- [ ] **Step 3: Implement PDF custom fields rendering**

```dart
// qr_pdf_exporter.dart
// In card rendering loop, after QR image:
if (payload.customFields != null && payload.customFields!.isNotEmpty) {
  payload.customFields!.forEach((k, v) {
    pdf.drawText('$k: $v', style: smallStyle);
  });
}
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/qr_pdf_custom_fields_test.dart`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add lib/core/utils/qr_pdf_exporter.dart test/qr_pdf_custom_fields_test.dart
git commit -m "feat(qr/pdf): include custom fields in QR payload and PDF export"
```

---

### Task 11: Integration Test & Polish

**Files:**
- Modify: `test/integration_test.dart` (new)
- Run: `flutter analyze`, `flutter test`, `dart format .`

**Interfaces:**
- Consumes: All above
- Produces: End-to-end verification

- [ ] **Step 1: Write integration test**

```dart
// test/integration_test.dart
testWidgets('Full flow: scan QR with custom fields → form → save → list → filter → export CSV → import', (tester) async { ... });
```

- [ ] **Step 2: Run full test suite**

Run: `flutter test`
Expected: All PASS

- [ ] **Step 3: Static analysis**

Run: `flutter analyze`
Expected: No errors, no warnings

- [ ] **Step 4: Format**

Run: `dart format .`

- [ ] **Step 5: Commit**

```bash
git add test/integration_test.dart
git commit -m "test: add integration test for search/filter/custom fields flow"
```

---

## Execution Notes

- Tasks 1-4 are sequential (database → models → repo → providers)
- Tasks 5-10 can run in parallel after Task 4 (UI, config, form, repo save, CSV, PDF)
- Task 11 depends on all prior tasks
- **Subagent-driven recommended**: 11 tasks with clear interfaces; Tasks 1, 3, 4, 8 marked `per-task` review
- Branch: `feat/search-filter-custom-fields` from `main`