# Feature Suggestions — buku_tamu_qr

## Current Capabilities (Baseline)
- QR scan → form → dedup (unique `qrPayload` JSON) → SQLite (Drift)
- AES-256-CBC encrypted QR payloads
- CSV import/export + template download
- PDF QR export (A4, 2×3 grid, 6/page)
- Search/filter: nama, instansi, noMeja, kehadiran, date range
- Pagination (20/page), infinite scroll
- Material 3, Riverpod, go_router

---

## 🟢 Quick Wins (Low Effort, High Value)

| Feature | Effort | Value | Description |
|---------|--------|-------|-------------|
| **Bulk actions** | 1-2 days | ★★★ | Multi-select in list: delete, export selected, mark attendance |
| **Guest check-in timestamp update** | 1 day | ★★★ | Re-scan existing guest → update `scannedAt` (re-check-in) |
| **Statistics dashboard** | 1-2 days | ★★★ | Top cards: total, hadir/tidak, today, this week, unique instansi |
| **Custom fields in form** | 1-2 days | ★★★ | `customFields` already in schema; render dynamic form fields from QR |
| **QR code scanner settings** | 0.5 day | ★★ | Torch toggle, zoom, camera selector (front/back) |
| **Export filtered CSV** | 0.5 day | ★★ | Current export = all; add filtered export matching search/filter |
| **Guest photo capture** | 1-2 days | ★★ | Camera/galery → store path in `customFields` or new column |
| **Sort options** | 0.5 day | ★★ | Sort by: nama, instansi, noMeja, scannedAt, createdAt (asc/desc) |

---

## 🟡 Medium Features (Moderate Effort, High Value)

| Feature | Effort | Value | Description |
|---------|--------|-------|-------------|
| **Event/Session support** | 3-5 days | ★★★★ | Multiple events: create event → guests scoped to event → switcher in AppBar |
| **Thermal printer integration** | 3-5 days | ★★★★ | Print badge/sticker on check-in (esc_pos_bluetooth, Sunmi, Bixolon) |
| **Badge/nametag designer** | 3-4 days | ★★★ | Visual builder: logo, fields, QR position → PDF export for pre-print |
| **RSVP / Pre-registration** | 4-6 days | ★★★★ | Import guest list → generate unique QR per guest → email/WhatsApp share |
| **Check-in kiosk mode** | 2-3 days | ★★★ | Full-screen scanner, auto-submit, sound/haptic, no nav drawer |
| **Offline sync engine** | 5-8 days | ★★★★ | Local-first → background sync to Firebase/Supabase/REST when online |
| **Multi-device merge** | 4-6 days | ★★★ | Conflict resolution (last-write-wins, manual) for same event on multiple phones |
| **Analytics & charts** | 2-3 days | ★★ | fl_chart: attendance over time, by instansi, by hour, no-show rate |

---

## 🔴 Major Features (High Effort, Strategic Value)

| Feature | Effort | Value | Description |
|---------|--------|-------|-------------|
| **Web admin dashboard** | 2-3 weeks | ★★★★★ | React/Flutter Web: real-time monitor, manage events, export, user roles |
| **Multi-language (i18n)** | 1-2 weeks | ★★★ | arb files, dynamic locale switch, RTL support |
| **Accessibility (WCAG AA)** | 1-2 weeks | ★★★ | Screen reader, contrast, focus order, scalable text |
| **Plugin/extension system** | 3-4 weeks | ★★★ | Dart plugin registry: custom validators, exporters, sync targets |
| **White-label / theming** | 1-2 weeks | ★★ | Custom colors, logo, splash, package name per client |

---

## 🎯 Recommended Priority Questions

To narrow to 2-3 priorities, answer:

1. **Deployment model**
   - [ ] Single event, one-off (wedding, seminar)
   - [ ] Recurring events (weekly meetup, monthly seminar)
   - [ ] Multi-event conference (multiple rooms/tracks)
   - [ ] Permanent installation (office reception, coworking)

2. **Printing needs**
   - [ ] None
   - [ ] Pre-printed badges (design → PDF → print shop)
   - [ ] On-site thermal printer (badge/sticker per check-in)
   - [ ] Both

3. **Sync / Collaboration**
   - [ ] Single device only (offline-only)
   - [ ] Multiple devices, same event (need merge/sync)
   - [ ] Cloud dashboard for organizers (real-time view)
   - [ ] Post-event data export only

4. **Scale**
   - [ ] < 100 guests
   - [ ] 100–1,000
   - [ ] 1,000–10,000
   - [ ] 10,000+

5. **Current pain points** (free text)

---

## 📋 Next Steps

1. You pick 2-3 features from above (or propose others)
2. I convert to spec-driven plan with acceptance criteria
3. Implementation via TDD + subagent-driven-development
4. Verification before completion (analyze, test, build)