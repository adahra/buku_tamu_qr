# Design: Search/Filter + Pagination + Custom Fields (Dynamic Form)

## Intent & Why
Operator needs to quickly find guests in large lists (500+), filter by attendance status/date/meja, and capture event-specific data (dietary, no HP, email, kategori) without code changes.

## Goals
1. **Search/Filter**: Real-time search by nama/instansi; filter chips for kehadiran, date range, noMeja
2. **Pagination**: Infinite scroll (load 50 at a time) for smooth performance at scale
3. **Custom Fields**: Admin-configurable extra fields stored as JSON; rendered dynamically in form; included in CSV/QR/PDF

## Non-Goals
- Cloud sync, multi-device, thermal printer, event/session support, role-based access

## Constraints
- Offline-only, single operator, Flutter 3.13+, Drift SQLite, Riverpod, go_router
- Schema migration required (add `customFields` JSON column)
- Backward compatible: existing guests without custom fields work unchanged

## Approaches Considered

### Search/Filter
| Approach | Trade-off | Decision |
|----------|-----------|----------|
| Client-side filter (filter in Flutter) | Simple, but loads all rows into memory | ❌ Fails at 1000+ guests |
| Server-side filter (SQL WHERE) | Scales, uses indexes, keeps memory low | ✅ Drift supports dynamic WHERE |
| Hybrid (search client, filter server) | Complex for marginal gain | ❌ |

**Pick**: Server-side filter via Drift. Add `getFiltered()` to repository with `searchQuery`, `kehadiranFilter`, `dateRange`, `noMejaFilter`, `limit`, `offset`.

### Pagination
| Approach | Trade-off | Decision |
|----------|-----------|----------|
| Offset pagination (LIMIT/OFFSET) | Simple, but OFFSET slow on large tables | ✅ Fine for <10k rows; add index on scannedAt |
| Cursor pagination (WHERE scannedAt < ?) | Faster, but complex with filters | ❌ Overkill |
| Infinite scroll + `FutureProvider.family` | Riverpod-native, caches pages | ✅ |

**Pick**: Offset pagination with `scannedAt` index. `guestListProvider` becomes `FutureProvider.family<List<GuestModel>, FilterParams>`.

### Custom Fields
| Approach | Trade-off | Decision |
|----------|-----------|----------|
| Separate table `guest_custom_fields` | Normalized, queryable | ❌ Over-engineering; fields are opaque to app |
| JSON column `customFields` on `guests` | Simple, flexible, single row | ✅ Drift supports `BlobColumn`/`TextColumn` for JSON |
| Separate `events` table with field definitions | Needed for multi-event | ❌ Non-goal |

**Pick**: JSON text column `customFields` on `guests` table. Admin config stored in `SharedPreferences` as JSON schema:
```json
[
  {"key": "noHp", "label": "No HP", "type": "text", "required": false},
  {"key": "email", "label": "Email", "type": "email", "required": false},
  {"key": "kategori", "label": "Kategori", "type": "select", "options": ["VIP", "Reguler", "Staff"], "required": true},
  {"key": "dietary", "label": "Dietary", "type": "multiselect", "options": ["Vegetarian", "Halal", "Gluten-free"], "required": false}
]
```

## Data Model Changes

### Database (`app_database.dart`)
```dart
class Guests extends Table {
  // ... existing columns
  TextColumn get customFields => text().nullable().customConstraint('DEFAULT \'{}\'')(); // JSON string
}
```
Migration: v1 → v2 adds column with default `'{}'`.

### Domain Models
- `GuestModel`: add `Map<String, dynamic> customFields` (from JSON column)
- `QrPayload`: add `Map<String, dynamic>? customFields` (optional, for QR round-trip)
- `CustomFieldConfig`: new model for admin schema

### Repository
```dart
Future<List<GuestModel>> getFiltered({
  String? searchQuery,
  bool? kehadiranFilter,
  DateTimeRange? dateRange,
  String? noMejaFilter,
  int limit = 50,
  int offset = 0,
}) async { ... }

Future<int> countFiltered({...}) async { ... }
```

## UI/UX

### HomeScreen
- **AppBar**: Search field (expands on tap), filter icon → bottom sheet with chips
- **List**: `ListView.builder` with `NotificationListener<ScrollNotification>` for pagination
- **Empty/Loading/Error**: Per existing patterns
- **Filter state**: `StateProvider<FilterParams>` + `FutureProvider.family`

### FormScreen
- **Dynamic fields**: After fixed fields (nama, instansi, noMeja, kehadiran), render custom fields from config
- **Validation**: Required fields enforced; type-specific (email, numeric, select)
- **Pre-fill**: From QR payload `customFields` if present
- **Save**: Merge into `customFields` JSON column

### Import/Export
- **CSV Export**: Flatten custom fields as columns `cf_<key>` (e.g., `cf_noHp`, `cf_kategori`)
- **CSV Import**: Parse `cf_*` columns back into `customFields` map
- **QR Payload**: Include `customFields` in JSON if non-empty
- **PDF QR Export**: Show custom fields as key-value lines under QR

## Admin Config Screen (New)
- Route: `/admin/custom-fields`
- List current fields with drag-to-reorder
- Add/edit/delete field dialog (key, label, type, required, options for select)
- Save to `SharedPreferences` → `customFieldConfigProvider`
- **Access**: Hidden (long-press app title 3×) or separate admin build flavor

## Migration Strategy
1. `flutter pub run build_runner build` after schema change
2. Drift migration `onUpgrade`: `ALTER TABLE guests ADD COLUMN customFields TEXT DEFAULT '{}'`
3. Existing guests: `customFields` = `{}` (empty map)
4. No data loss; backward compatible

## Risks & Mitigations
| Risk | Mitigation |
|------|------------|
| JSON column not queryable for filtering custom fields | Acceptable; custom fields are display-only, not filterable in v1 |
| Large customFields JSON bloats rows | Limit total size (e.g., 10KB); validate in repo |
| Schema migration fails on existing devices | Test migration locally; wrap in try/catch with fallback |
| Form performance with many custom fields | Lazy render; max 20 fields config limit |

## Acceptance Criteria
1. Search by nama/instansi returns results <200ms at 1000 guests
2. Filter chips (kehadiran, date, meja) combine correctly
3. Scroll loads next 50 guests seamlessly
4. Admin can add 5 custom field types; form renders all correctly
5. CSV export/import round-trips custom fields
6. QR code includes custom fields; PDF shows them
7. Migration v1→v2 preserves all existing guests