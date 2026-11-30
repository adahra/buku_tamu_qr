# Feature Brainstorming Plan — buku_tamu_qr

## Context
User asked "Fitur apa lagi yang bisa ditambahkan di projek ini?" (What other features can be added to this project?). This is a discovery/brainstorming request, not a build request. Need to present options and let user choose direction before any implementation.

## Approach
1. Present categorized feature suggestions with effort/value assessment
2. Ask clarifying questions to narrow scope based on deployment scenario
3. User selects 2-3 priorities → those become a concrete plan for implementation

## Critical Files & Anchors
- `lib/presentation/screens/home_screen.dart` — main list, search/filter insertion point
- `lib/presentation/screens/form_screen.dart` — form fields, custom fields extension point
- `lib/data/repositories/guest_repository.dart` — query/filter/bulk operations
- `lib/core/providers.dart` — provider for filtered/paginated list
- `lib/domain/models/qr_payload.dart` — schema for custom fields

## Verification
- User confirms priority features
- Clear deployment context established (single event vs recurring, standalone vs synced, printing needs)

## Assumptions & Contingencies
- If user wants immediate implementation: convert top picks to spec-driven plan
- If backend/sync mentioned: prioritize sync engine over local features
- If printing needed: evaluate thermal printer packages (esc_pos_bluetooth, sunmi_printer)