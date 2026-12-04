# Capability Map: buku_tamu_qr — V1 Enhancement

Deployment: single event one-off · pre-printed badges · single device · 100–1,000 guests.

| Module id | Responsibility | Depends on |
|---|---|---|
| guest-list-ops | Bulk multi-select (delete/export/mark), sort options, export filtered CSV, re-check-in timestamp update | — |
| registration | Custom fields in form (dynamic from QR), RSVP/pre-registration (import list → unique QR per guest for pre-print) | guest-list-ops |
| insights | Statistics dashboard (total, hadir/tidak, today, week, unique instansi) | guest-list-ops |
| scanning | Scanner settings (torch, zoom, camera selector) | — |

Build order: guest-list-ops → registration, insights, scanning

## Deferred (contradicted deployment answers)
- Event/session support — single event one-off.
- Thermal printer — pre-printed badges, not on-site.
- Offline sync engine — single device only.