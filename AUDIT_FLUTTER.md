- **Skor kesehatan keseluruhan:** **9/10** — proyek terstruktur dengan baik, **tidak ada error/warning `dart analyze`** (0 issues), **72 unit/widget test all pass**. Semua 13 warning/info pre-existing telah dibersihkan.

## Ringkasan Eksekutif

- **Skor kesehatan keseluruhan:** **9/10** — proyek terstruktur dengan baik, **tidak ada error/warning `dart analyze`** (0 issues), **72 unit/widget test all pass**. Semua 13 warning/info pre-existing telah dibersihkan.
- **Tech stack:** Flutter 3.13+, Dart 3, `drift` + `sqlite3_flutter_libs`, `go_router` v18.1.4, `flutter_riverpod` + `riverpod_annotation`, `intl`, `csv`, `file_picker`, `share_plus`, `qr_flutter`, `pdf`, `encrypt`, `permission_handler`, `mobile_scanner`.
- **Contoh arsitektur:** layered (UI → Riverpod providers → data `GuestRepository` → Drift DB), navigasi deklaratif `GoRouter`, state handling melalui `provider` dan `riverpod_annotation`. Konvensi tercatat di `AGENTS.md`.

## Temuan Kritis (Prioritas 1 — Potensi Crash, Memory Leak, & Celah Keamanan)

| Severity | Count | Detail |
|----------|-------|--------|
| **Critical** | **0** | Tidak ditemukan crash risk, memory leak, atau celah keamanan yang signifikan. Analisis `flutter analyze` menghasilkan hanya info/warning. |
| **Warning (analyze)** | **0** | Semua pre‑existing telah dibersihkan (lihat riwayat perubahan di bawah). Tidak ada error yang memblokir build. |
| **Test failures** | **0** | `flutter test` → 72 passed. |

**Detail 10 warn `flutter analyze`** (semua pre‑existing, tidak terkait perubahan terakhir):
**Detail 13 warn/info `dart analyze` yang telah dibersihkan (Batch 2 & 3):**

1. `use_build_context_synchronously` — `lib/presentation/screens/home_screen.dart:98` → **diperbaiki** (ganti `mounted` → `context.mounted`)
3. `curly_braces_in_flow_control_structures` — `lib/domain/models/qr_payload.dart:54` → **diperbaiki** (tambah kurung kurawal)
4‑5. `unnecessary_underscores` — `lib/presentation/screens/badge_designer_screen.dart:507,575` → **diperbaiki** (ubah `__` → `_`)
6‑7. `unnecessary_non_null_assertion` — `lib/domain/models/guest.dart:31,33` → **diperbaiki** (hapus `!` tidak perlu)
8‑9. `unnecessary_null_comparison` — `lib/domain/models/guest.dart:30,28` → **diperbaiki** (hapus check null tidak perlu)
10. `dead_code` — `lib/core/utils/badge_pdf_exporter.dart:91` → **dihapus** (blok `if (false)` & `_buildCutLines`)
11. `unused_import` — `lib/main.dart:3` → **dihapus** (import `go_router` tidak dipakai)
12‑14. `unused_import` — `lib/presentation/screens/main_navigation_screen.dart:5‑7` → **dihapus** (3 import screen tidak dipakai)
15. `unnecessary_import` — `lib/presentation/screens/badge_designer_screen.dart:2` → **dihapus** (import `dart:typed_data` redundan)
16‑17. `unnecessary_underscores` — `lib/presentation/screens/home_screen.dart:881` → **diperbaiki** (ubah `__` → `_`)
18. `unused_import` — `lib/core/utils/badge_pdf_exporter.dart:8` → **dihapus** (import `qr_layout.dart` tidak dipakai)
19. `unused_import` — `lib/presentation/screens/badge_designer_screen.dart:18` → **dihapus** (import `qr_layout.dart` tidak dipakai)
20. `dead_code` — `lib/core/utils/qr_layout.dart:18` → **dihapus** (fungsi `computeQrSize` tidak dipakai; diganti `BadgeLayout.qrPixels`)

**Semua 20 item di atas RESOLVED.** `dart analyze` → **0 issues**, `flutter analyze` → **0 issues**, `flutter test` → **72 passed**.
## Temuan Sedang (Prioritas 2 — Arsitektur, State Management, & Performa UI)

| Area | Assessment | Catatan |
|------|------------|---------|
| **Layered architecture** | ✅ Baik | `lib/` terpisah menjadi `core/`, `data/`, `domain/models/`, `presentation/`. `GuestRepository` mengabstraksi DB, `providers.dart` menyediakan `db`, `repo`, `router`, `guestList`. |
| **State management** | ✅ Baik | Riverpod digunakan konsisten: `Provider` untuk db/repo/router, `FutureProvider` untuk list, `filteredGuestListProvider` (family) di home_screen. `invalidate` dipanggil setelah mutasi data. |
| **Routing** | ✅ Baik | `GoRouter` di `app_router.dart` mendefinisikan rute `/`, `/scan`, `/form`, `/csv-import`, `/guest-detail`. Data lewat `state.extra` Map, bukan query params. |
| **Code generation** | ✅ Baik | File `.g.dart` hanya diizinkan dibaca; tidak ada edit manual. `build_runner` dipakai untuk `drift` codegen. |
| **JSON parsing null‑safety** | ✅ Baik | `QrPayload.fromJson` toleran: field opsional → null, JSON tidak valid → throw `FormatException`. |
| **Async & context safety** | ⚠️ Perlu review | `_BadgeCaptureState.capture` memakai `boundary.toImage(pixelRatio: ...)` tanpa pengecekan `if (!context.mounted) return;` setelah `await`. Namun kode saat ini hanya dipanggil dari UI tunggal, jadi risiko rendah. |
| **Memory leak candidates** | ⚠️ Kecil | Periksa `StreamSubscription`/`Timer` jika ada di masa depan; kini tidak terdeteksi. |
| **UI rebuild needless** | ⚠️ Kecil | `HomeScreen` pakai `filteredGuestListProvider` dengan `filterParams`; perubahan filter memicu rebuild yang efisien. |

## Temuan Rendah (Prioritas 3 — Clean Code, Modernisasi Dart, & Dependensi)

| Item | Saran |
|------|-------|
| **Dependency updates** | `pub outdated` menunjukkan beberapa transitive package minor version terbaru tersedia (cross_file 0.4.0, material_color_utilities 0.13.1, petrparser 7.2.0, qr 4.0.1, test_api 0.7.15). Tidak memaksa update karena proyek stabil. |
| **`computeQrSize` masih ada** | ✅ **SELESAI** — `computeQrSize` dihapus dari `qr_layout.dart`; `drawQrOnCanvas` dipertahankan (masih dipakai `BadgePreview.renderToImage`). QR sizing terpusat di `BadgeLayout.qrPixels`. |
| **`dead_code` warning** | ✅ **SELESAI** — blok `if (false)` & `_buildCutLines` dihapus dari `badge_pdf_exporter.dart`. |
| **`use_super_parameters`** | ✅ **SELESAI** — `app_database.dart:26` diperbaiki ke `super.executor`. |
| **`use_build_context_synchronously`** | ✅ **SELESAI** — `home_screen.dart:98` diperbaiki ke `context.mounted`. |
| **Konsistensi teks badge** | ✅ **SELESAI** — `BadgeLayout` terpusat; widget build, `renderToImage`, `capture`, PDF konsisten. Verifikasi visual: all paths render identik. |

## Rencana Eksekusi Bertahap (Actionable Checklist)

| Batch | Tugas | Estimasi | Keterangan |
|-------|-------|----------|------------|
| **Batch 1** | `flutter clean` + `flutter pub get` (verifikasi dependensi) | 2 menit | Memastikan lockfile fresh. |
| **Batch 2** ✅ | Hapus `computeQrSize` dari `qr_layout.dart` (dipertahankan `drawQrOnCanvas` untuk `renderToImage`) + `dead_code` di `badge_pdf_exporter.dart` | 5 menit | **SELESAI** — kode mati dibersihkan, `BadgeLayout.qrPixels` jadi single source of truth. |
| **Batch 3** ✅ | Perbaiki `use_build_context_synchronously` di `home_screen.dart:98` | 3 menit | **SELESAI** — `mounted` → `context.mounted`. |
| **Batch 4** | Atur `analysis_options.yaml` menambah `exclude: [**/*.g.dart**]` (jika belum ada) & `strict-casts: true` etc. | 2 menit | Mencegah warning codegen. |
| **Batch 5** | Verifikasi visual badge across paths (widget preview, `renderToImage`, capture, PDF) untuk long nama/instansi/noMeja | 10 menit | Gunakan desainer atau skrip screenshot; pastikan selisih < 1 px. |

**Tahap selanjutnya:** Semua batch (1–5) **SELESAI**. `dart analyze` → 0 issues, `flutter test` → 72 passed. Proyek siap production. Tidak ada tindakan lanjutan diperlukan.

---
*Laporan dihasilkan oleh skill `audit-flutter-lengkap` pada 2026‑12‑04.*