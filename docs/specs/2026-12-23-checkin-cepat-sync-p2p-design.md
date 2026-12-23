# Mode Check-in Cepat & Sinkronisasi P2P (Design)

**Status:** draft (menunggu approval) · **Tanggal:** 2026-12-23 · **App:** Hadir (`id.hadir.app`)

## Tujuan

Panitia berdiri di pintu masuk acara, masing-masing memegang HP Android (2 sampai 4 HP, bisa lebih). Tamu sudah membawa QR dari undangan/daftar yang diimpor panitia. Yang dibutuhkan:

1. **Check-in cepat** — satu kali scan langsung menandai tamu hadir, dengan umpan balik besar dan jelas, tanpa membuka form registrasi. Kamera langsung siap untuk tamu berikutnya.
2. **Sinkronisasi P2P tanpa server** — semua HP bertukar data tamu dan status kehadiran lewat hotspot salah satu HP, dipandu dengan scan QR. Tidak ada internet, tidak ada server. Mendukung 3–4 HP (hingga batas klien hotspot, umumnya 8+).

## Kenapa sekarang belum cukup

- `ScanScreen` (`lib/presentation/screens/scan_screen.dart`) selalu `context.push('/form', extra: {'qrPayload': payload})`. Untuk tamu yang sudah punya QR, operator harus menekan simpan setiap scan — antrean pintu melambat, dan `scannedAt` tertimpa.
- `Guests` hanya punya `kehadiran` (bool?) tanpa waktu check-in; `scannedAt` adalah waktu registrasi, bukan waktu hadir.
- Database ada di satuan perangkat; dua HP = dua database terpisah. Statistik di masing-masing HP hanya mencakup tamu yang di-scan HP itu.
- `AndroidManifest.xml` belum punya izin `INTERNET`.

## Non-goals / anti-goals

- Tidak menyinkronkan pengaturan (PIN, badge config), dan **tidak menyinkronkan penghapusan** (tamu yang dihapus di satu HP tetap ada di HP lain sampai dihapus manual).
- Tidak ada auto-discovery, mDNS, Nearby Connections, Wi-Fi Direct, atau server/cloud.
- Tidak ada sinkronisasi real-time/streaming — sinkronisasi adalah aksi manual berdurasi beberapa detik saat HP berdekatan.
- Tidak ada acara multi-profil, tidak ada perubahan pada ekspor/impor CSV.
- Tidak menambah dependency baru.

## Keputusan scope

| Pertanyaan | Keputusan | Alasan |
|---|---|---|
| Basis data check-in | Tambah kolom `checkinAt` (nullable, epoch ms), schema naik ke **v6** | Membedakan waktu registrasi vs waktu hadir; "sudah check-in 09:02" akurat. Migrasi hanya `addColumn` |
| Cara sinkron | **Hotspot + QR pairing**, HTTP lokal (`dart:io` `HttpServer`/`HttpClient`), payload JSON | Tanpa server/internet; pakai ulang kamera QR (`mobile_scanner`) dan `qr_flutter`; tanpa plugin baru |
| Topologi | Bintang: satu HP jadi **tuan rumah** (host), HP lain (3–4 HP) **bergabung** satu per satu ke hotspot host. Host tetap menerima join berulang selama layar sinkron terbuka; tiap join = tukar snapshot penuh | Satu host melayani semua HP tanpa perlu sinkron antar-HP; tiap HP yang bergabung langsung mendapat gabungan semua data yang sudah masuk ke host |
| Aturan konflik | Kunci `idUnik` (jika ada) fallback `qrPayload`; tamu baru digabung; `kehadiran=Ya` menang; `checkinAt` paling awal dipertahankan; field kosong diisi, field terisi tidak ditimpa | Sinkronisasi idempoten dan aman diulang; tidak ada data hadir yang hilang |
| QR pairing | Berisi JSON `{type:"hadir_sync", v:1, ips:[...], port, token}`; semua IPv4 lokal non-loopback (hotspot diutamakan); token acak 128-bit per sesi | HP bisa punya Wi-Fi + hotspot sekaligus; klien mencoba tiap IP sehingga tidak perlu menebak antarmuka; token mencegah HP asing mengirim data |
| Izin Android | Tambah `android.permission.INTERNET` | Wajib untuk socket lokal; izin normal tanpa prompt |
| Umpan balik check-in | Kartu hasil besar berwarna + `HapticFeedback` + `SystemSound` | Tanpa dependency audio; operator melihat & mendengar dari jarak dekat |
| QR tidak dikenal | Kartu merah + tombol **Daftarkan Tamu** (buka `/form`) dan **Lanjut Scan** | Tidak mengubah alur registrasi yang sudah ada; operator tetap bisa mendaftarkan tamu walk-in |
| Kasus sudah hadir | Kartu kuning "Sudah check-in • HH:mm", tidak menulis ulang `checkinAt` | Scan ganda tidak merusak data |
| Data ±ribuan tamu | Snapshot penuh JSON; batas ukuran body 10 MB, timeout 15 detik | Ratusan–ribuan tamu hanya beberapa ratus KB; delta sync tidak perlu |

## Arsitektur

| File | Tanggung jawab | Bergantung pada |
|---|---|---|
| `lib/data/database/app_database.dart` | Kolom `checkinAt` di `Guests`, `schemaVersion => 6`, langkah migrasi `from <= 5 && to >= 6` | drift (lalu `build_runner`) |
| `lib/domain/models/guest.dart` | Field `checkinAt` (DateTime?) di `GuestModel`, `fromDrift`/`toDrift`, `==`/`hashCode` | — |
| `lib/data/repositories/guest_repository.dart` | `checkInByPayload(QrPayload)`; `mergeGuests(List<GuestModel>)`; `upsertFromQr` mengisi `checkinAt` saat tamu disimpan hadir; `restoreFromBackup` ikut menyimpan `idUnik` dan `checkinAt`; `getStats`/tren per jam memakai `checkinAt ?? scannedAt` | drift |
| `lib/core/utils/sync_protocol.dart` | Murni: encode/decode payload sync (`{format:'hadir_sync', v:1, guests:[...]}`), encode/decode QR pairing (berisi daftar IP kandidat), aturan merge ditulis sebagai fungsi murni atas daftar tamu | `dart:convert` |
| `lib/core/services/sync_service.dart` | `startHost()` (bind `HttpServer` di `0.0.0.0:0`, kumpulkan semua IP lokal non-loopback, token, QR string, handler `POST /sync`); `joinWithQr(String raw)` (parse QR, coba tiap IP kandidat, POST snapshot, merge respons); `stop()` | `dart:io`, `SyncProtocol`, `GuestRepository` |
| `lib/presentation/screens/checkin_screen.dart` | Layar kamera check-in cepat + kartu hasil + counter hadir/total | `mobile_scanner`, `permission_handler`, Riverpod, repo |
| `lib/presentation/screens/sync_screen.dart` | Menu Sinkronisasi: dua mode (Tuan Rumah / Gabung). Tuan rumah: instruksi hotspot, tombol mulai, QR `qr_flutter`, status menunggu, ringkasan hasil. Gabung: scan QR host, progres, ringkasan/error | `SyncService`, `mobile_scanner`, `qr_flutter` |
| `lib/core/router/app_router.dart` | Rute `/checkin` dan `/sync`, full-screen `parentNavigatorKey: rootNavigatorKey` | go_router |
| `lib/presentation/screens/home_screen.dart` | Tombol kedua di samping "Scan QR": **Check-in** (ikon `how_to_reg`) → `/checkin` | go_router |
| `lib/presentation/screens/more_screen.dart` | Tile **Sinkronisasi Data** → `/sync` | go_router |
| `lib/core/utils/backup_service.dart` | Ikut menulis `checkinAt` (opsional); parse menerima backup lama tanpa `checkinAt`; backup juga menyertakan `idUnik` bila ada; `formatVersion` tetap 1 (field tambahan opsional) | — |
| `lib/core/constants/app_strings.dart` | String UI baru (Bahasa Indonesia) | — |
| `android/app/src/main/AndroidManifest.xml` | `<uses-permission android:name="android.permission.INTERNET" />` | — |

### Contracts

```dart
// guest_repository.dart
sealed class CheckInResult {}
class CheckInSuccess extends CheckInResult {
  final GuestModel guest;        // kehadiran=true, checkinAt terisi
}
class CheckInAlready extends CheckInResult {
  final GuestModel guest;        // checkinAt bisa null (data lama)
}
class CheckInNotFound extends CheckInResult {
  final QrPayload payload;       // untuk tombol "Daftarkan Tamu"
}

Future<CheckInResult> checkInByPayload(QrPayload payload);

class MergeResult {
  final int added, updated, unchanged;
}
Future<MergeResult> mergeGuests(List<GuestModel> incoming);

// sync_protocol.dart (murni, tanpa dart:io)
class SyncGuest { /* qrPayload, nama, instansi, noMeja, kehadiran,
                     idUnik, customFields, scannedAt, createdAt, checkinAt */ }
String encodeSyncPayload(Iterable<GuestModel> guests);
List<GuestModel> decodeSyncPayload(String json); // tanpa id lokal (0), divalidasi
String encodePairingQr({required List<String> ips, required int port, required String token});
class PairingInfo { final List<String> ips; final int port; final String token; }
PairingInfo decodePairingQr(String raw);         // FormatException kalau bukan QR hadir_sync

// sync_service.dart
class SyncHostSession {
  final String qrData;
  final List<String> ips;
  final int port;
  final Stream<MergeResult> results; // satu event per join yang sukses
  Future<void> stop();
}
Future<SyncHostSession> startHost();
Future<MergeResult> joinWithQr(String rawQr);
```

### Alur check-in cepat

```
Home → "Check-in" → /checkin (kamera langsung, app bar: "Hadir 12 / 150")
Scan QR → QrPayload.fromJson (dekripsi otomatis untuk QR terenkripsi)
  → repo.checkInByPayload(payload)
  ├─ CheckInSuccess → kartu hijau: nama besar, instansi, "Meja 5",
  │    "Hadir • 09:14", getar kuat + bunyi → auto-lanjut 2 dtk
  ├─ CheckInAlready → kartu kuning: "Sudah check-in • 09:02" → auto-lanjut 2 dtk
  └─ CheckInNotFound → kartu merah: "Tamu tidak ditemukan" (+ nama dari QR
       bila ada), tombol "Daftarkan Tamu" (/form) dan "Lanjut Scan"
Selama kartu tampil kamera berhenti & scan diabaikan; setelah lanjut,
kamera start lagi. Keluar layar → invalidateGuestLists().
```

Aturan teknis:
- `checkInByPayload`: cari by `idUnik` (jika payload punya) lalu fallback `qrPayload` — sama seperti `upsertFromQr`. Jika ketemu dan `kehadiran == true` → `CheckInAlready` tanpa menulis DB. Jika ketemu dan belum hadir → update `kehadiran = true`, `checkinAt = now`; `scannedAt` **tidak** diubah. Jika tidak ketemu → `CheckInNotFound` tanpa insert.
- `upsertFromQr` (dipakai form, termasuk tombol Daftarkan Tamu): bila tamu disimpan dengan `kehadiran = true` dan `checkinAt` masih null (insert baru atau update dari belum hadir), isi `checkinAt = now`. Jadi tamu walk-in yang didaftarkan hadir langsung punya jam check-in.
- Kartu kuning untuk data lama dengan `checkinAt` null menampilkan "Sudah check-in" tanpa jam.
- Statistik yang berbasis waktu (hari ini, minggu ini, jam tersibuk) memakai `checkinAt ?? scannedAt`, karena `scannedAt` tetap waktu registrasi. Data lama tanpa `checkinAt` otomatis jatuh ke `scannedAt`.
- Counter di app bar memakai `getStats()` yang sudah ada (total + hadir), diperbarui setelah tiap scan.
- Lifecycle kamera mengikuti pola `ScanScreen` (`WidgetsBindingObserver`, stop saat paused/detached, controller bisa di-inject untuk test).
- Umpan balik: `HapticFeedback.heavyImpact()` (sukses), `HapticFeedback.mediumImpact()` (sudah hadir), `HapticFeedback.vibrate()` (tidak ditemukan), plus `SystemSound.play(SystemSoundType.click/alert)`. Tanpa dependency audio.

### Alur sinkronisasi (hotspot + QR)

Persiapan (sekali di awal acara): pastikan kedua HP punya data tamu yang sama — impor CSV yang sama di keduanya, atau HP B gabung sinkron dulu sebelum acara.

Tuan rumah (HP A):
1. Buka **Lainnya → Sinkronisasi Data** → pilih **Tuan Rumah**.
2. Panduan singkat: "Nyalakan hotspot di HP ini, lalu minta HP satunya bergabung ke hotspot tersebut." Tombol "Buka Pengaturan Hotspot" (opsional; cukup teks panduan bila tidak memungkinkan) dan tombol **Mulai**.
3. `startHost()`: bind server, tampilkan QR pairing + daftar alamat `ip:port` kandidat. Layar berstatus "Menunggu HP lain…".
4. Saat HP B mengirim `POST /sync`: validasi token, `mergeGuests(incoming)`, balas snapshot tamu terbaru (setelah merge). Ringkasan tampil: "Tambah X · Perbarui Y · Tetap Z". Server tetap siap untuk join berikutnya sampai layar ditutup (dispose → `stop()`).

Bergabung (HP B):
1. Buka **Lainnya → Sinkronisasi Data** → pilih **Gabung**.
2. Scan QR yang tampil di HP A (kamera dalam layar yang sama, lifecycle sama seperti ScanScreen).
3. `joinWithQr(raw)`: parse QR → coba tiap IP kandidat berurutan (koneksi 2 dtk per IP) → `POST http://<ip>:<port>/sync` dengan header `X-Sync-Token: <token>` dan body `encodeSyncPayload(localGuests)` → terima snapshot host → `mergeGuests(snapshot)` → ringkasan "Tambah X · Perbarui Y".
4. Error ditampilkan sebagai kartu merah dengan tombol coba lagi: QR bukan QR sinkronisasi, tidak bisa terhubung (belum satu hotspot / host belum mulai), token ditolak, timeout 15 dtk.

Aturan merge (`mergeGuests`, idempoten):
- Cocokkan tiap tamu masuk: `idUnik` tidak kosong → cari baris lokal dengan `idUnik` sama; jika tidak ada, cocokkan `qrPayload` persis.
- Tidak ketemu → insert baru, pertahankan `scannedAt`/`createdAt`/`checkinAt` dari sumber (status `added`).
- Ketemu → gabung per field:
  - `nama`: isi hanya jika lokal kosong.
  - `instansi`, `noMeja`, `customFields` (`{}` dianggap kosong): isi hanya jika lokal kosong.
  - `kehadiran`: jika masuk `true` dan lokal bukan `true` → jadikan `true`; selain itu lokal dipertahankan.
  - `checkinAt`: ambil yang paling awal di antara dua nilai non-null; jika hanya satu non-null, pakai itu. Jika `kehadiran` menjadi `true` dan `checkinAt` masih null (data lama), biarkan null.
  - `idUnik`: isi jika lokal null.
  - `scannedAt`, `createdAt`, `qrPayload`: lokal dipertahankan.
  - Ada perubahan → `updated`; tidak ada → `unchanged`.
- Tidak ada penghapusan; tidak ada perubahan pada `AppSettings`.
- Semua penulisan dalam satu transaksi DB.

Keamanan & jaringan:
- Token acak 128-bit (`Random.secure`, base64url) per sesi host; setiap request wajib header yang cocok; token tidak cocok → 401 tanpa menyentuh DB.
- Hanya `POST /sync` yang dilayani; method/path lain → 404. Body dibatasi 10 MB, request timeout 15 dtk.
- IP lokal dikumpulkan dari `NetworkInterface.list(type: InternetAddressType.IPv4)` yang bukan loopback, diurutkan dengan rentang hotspot (`192.168.*`, `10.*`, `172.16–31.*`) lebih dulu; semuanya masuk ke QR. Jika hanya ada loopback → gagal dengan pesan "Nyalakan hotspot dulu". Klien mencoba tiap IP berurutan dengan timeout koneksi 2 dtk.
- Server dihentikan saat layar sinkron ditutup / app paused? Tidak — saat layar ditutup (`dispose`). Saat app paused kamera tetap dihentikan seperti layar scan lain.

## Testing

- `test/database_migration_test.dart`: v5 → v6 menambah kolom `checkinAt`, data lama tetap utuh dengan `checkinAt` null.
- `test/guest_repository_test.dart` (atau file baru `checkin_sync_repository_test.dart`): `checkInByPayload` untuk kasus sukses, sudah hadir (tidak menimpa `checkinAt`), tidak ditemukan (tidak insert), pencocokan via `idUnik` dan fallback `qrPayload`; `mergeGuests` untuk tambah, isi field kosong, `kehadiran=true` menang, `checkinAt` paling awal, idempoten (merge dua kali → `unchanged`), tidak menghapus.
- `test/sync_protocol_test.dart` (murni): roundtrip encode/decode payload sync, QR pairing encode/decode, QR asing → `FormatException`, payload rusak ditolak.
- `test/sync_service_test.dart`: host + join pada `127.0.0.1` (inject alamat/port agar tidak butuh hotspot) — pertukaran dua arah, token salah ditolak, kedua sisi punya hasil merge sama; host menerima join kedua kalinya; `stop()` menutup socket.
- `test/backup_service_test.dart`: roundtrip menyertakan `checkinAt` dan `idUnik`; backup lama tanpa field itu tetap bisa diparse; `restoreFromBackup` mempertahankan `idUnik` dan `checkinAt` (tidak hilang setelah backup → restore).
- Test `getStats`/tren jam: tamu dengan `checkinAt` hari ini dan `scannedAt` minggu lalu dihitung di hari ini; tamu lama tanpa `checkinAt` tetap memakai `scannedAt`.
- Test `upsertFromQr`: simpan dengan `kehadiran=true` mengisi `checkinAt`; update kehadiran jadi true mengisi `checkinAt`; simpan hadir ulang tidak menimpa `checkinAt`.
- Widget test: `checkin_screen` menampilkan tiga state kartu hasil (controller kamera di-inject, pola `scan_screen_lifecycle_test.dart`); `sync_screen` menampilkan panduan Tuan Rumah/Gabung.
- Verifikasi manual (device nyata): dua HP, satu jadi hotspot, sinkron sebelum acara, check-in terpisah, sinkron lagi, cocokkan statistik hadir di kedua HP.

## Risiko & catatan

- Beberapa merek HP membatasi `NetworkInterface.list` atau hotspot mengisolasi klien; mitigasi: tampilkan `ip:port` di layar host dan pesan error yang jelas. Diuji manual di perangkat target.
- Android 16+ memiliki perlindungan jaringan lokal; izin `INTERNET` normal sudah cukup untuk target saat ini — perlu dicek saat uji di perangkat dengan Android terbaru.
- Hotspot menguras baterai; sinkronisasi dilakukan berkala, bukan terus-menerus.
- Sinkronisasi penuh mengirim semua tamu tiap join; untuk ribuan tamu tetap cepat di Wi-Fi lokal (ratusan KB), tidak perlu delta sync.
- Untuk 3–4 HP: semua bergabung ke hotspot HP host dan masing-masing scan QR host. Host menggabungkan tiap kiriman dan membalas snapshot terbaru, jadi HP yang join belakangan langsung lengkap. HP yang join lebih awal tidak otomatis tahu data HP lain sampai ia scan QR host lagi; di akhir acara lakukan satu putaran join lagi dari semua HP (atau cukup host yang di-scan ulang) agar semua rekap sama.
- `docs/` dan `AGENTS.md` perlu diperbarui setelah implementasi (schema v6, rute `/checkin` & `/sync`, izin `INTERNET`, layar baru).
