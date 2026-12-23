# Mode Check-in Cepat & Sinkronisasi P2P Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Tambah mode check-in cepat (scan QR langsung menandai hadir) dan sinkronisasi data tamu antar 3–4 HP Android lewat hotspot + QR pairing, tanpa server/internet, sesuai spec.

**Architecture:** Schema v6 menambah `checkinAt`; repository menangani check-in, merge idempoten, dan statistik berbasis `checkinAt ?? scannedAt`. Protokol sinkron murni (`sync_protocol.dart`) dipisah dari transport (`sync_service.dart` memakai `dart:io` `HttpServer`/`HttpClient`). UI: layar `/checkin` dan `/sync`, tombol di Beranda dan Lainnya.

**Tech Stack:** Flutter/Dart 3.14, Drift (schema v6, `build_runner`), Riverpod, go_router, `mobile_scanner`, `qr_flutter`, `dart:io`, `dart:convert`.

**Spec:** `docs/specs/2026-12-23-checkin-cepat-sync-p2p-design.md`

## Global Constraints

- Bahasa UI: Indonesia; string baru di `lib/core/constants/app_strings.dart` (boleh konstanta kelas terpisah di file yang sama bila grup string panjang, tetapi tidak hardcode berulang).
- Tidak menambah dependency pub baru. Hanya izin Android baru: `android.permission.INTERNET`.
- Jangan edit `*.g.dart` manual; jalankan `flutter pub run build_runner build --delete-conflicting-outputs` setelah ubah schema.
- `sync_protocol.dart` murni: tanpa `dart:io`, tanpa plugin, bisa diuji di `flutter test`.
- Test command: `flutter test --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn -- <file>`; quality gate akhir: `flutter analyze` dan seluruh `flutter test` dengan dart-define yang sama.
- Format: `dart format .` sebelum commit. Commit per task, hanya file task itu.
- Sinkronisasi TIDAK mengirim penghapusan, `AppSettings`, PIN, atau badge config. Kunci dedup: `idUnik` (jika tidak kosong) fallback `qrPayload`.
- Waktu check-in: epoch milliseconds. `scannedAt` tidak diubah oleh check-in.

## Review Focus

- QR payload terenkripsi (`QrCrypto` di dalam `QrPayload.fromJson`) harus tetap lolos di check-in cepat dan tidak dianggap "QR tidak valid".
- Nama/instansi/meja berisi string kosong (`""`) harus diperlakukan seperti kosong saat merge (diisi dari sisi lain), bukan menimpa data.
- `checkinAt` null pada data lama: statistik jatuh ke `scannedAt`; kartu kuning tampil tanpa jam.
- Merge dijalankan dua kali berturut-turut harus idempoten (`added=0, updated=0` pada run kedua) dan tidak membuat baris duplikat ketika satu sisi punya `idUnik` dan sisi lain tidak.
- Koneksi join ke IP kandidat yang salah (Wi-Fi + hotspot) harus cepat gagal (<3 dtk per IP) dan lanjut ke IP berikutnya, bukan menggantung.

---

### Task 1: Schema v6, model `checkinAt`, backup/restore

**Files:**
- Modify: `lib/data/database/app_database.dart`
- Modify: `lib/domain/models/guest.dart`
- Modify: `lib/core/utils/backup_service.dart`
- Modify: `lib/data/repositories/guest_repository.dart` (`restoreFromBackup` hanya)
- Test: `test/database_migration_test.dart`, `test/backup_service_test.dart`, `test/repository_test.dart`

**Interfaces:**
- Consumes: existing `Guests` table, `GuestModel`, `BackupPayload`.
- Produces: kolom `Guests.checkinAt` (`IntColumn get checkinAt => integer().nullable()();`), `schemaVersion => 6`; `GuestModel.checkinAt` (`final DateTime? checkinAt;`, parameter opsional di constructor); `Guest.checkinAt` (int?); JSON backup memuat `checkinAt` (int?, opsional) dan `idUnik` (String?, opsional) per guest; `restoreFromBackup` menulis keduanya.

- [ ] **Step 1: Tulis tes yang gagal**

Di `test/database_migration_test.dart` tambah grup:
```dart
group('Database Schema v6', () {
  test('checkinAt column exists and defaults to null', () async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    await database.into(database.guests).insert(GuestsCompanion(
      qrPayload: const Value('{"id":"TAMU-001"}'),
      nama: const Value('Budi'),
      scannedAt: Value(DateTime.now().millisecondsSinceEpoch),
      createdAt: Value(DateTime.now().millisecondsSinceEpoch),
    ));
    final guest = await database.select(database.guests).getSingle();
    expect(guest.checkinAt, isNull);
    expect(database.schemaVersion, 6);
    await database.close();
  });
});
```
Di `test/backup_service_test.dart` tambah parameter opsional `int? checkinAt, String? idUnik` pada helper `_guest` (teruskan ke constructor `Guest`), lalu tambah tes:
```dart
test('round-trip preserves checkinAt and idUnik; old backup without them still parses', () {
  final json = buildBackupJson(
    appVersion: '1.0.0+1', schemaVersion: 6,
    guests: [_guest(qr: '{"id":"1"}', checkinAt: 123456, idUnik: 'UNIK-1')],
    settings: const [],
  );
  final parsed = parseBackupJson(json);
  expect(parsed.guests.single.checkinAt, 123456);
  expect(parsed.guests.single.idUnik, 'UNIK-1');
  final old = jsonDecode(json) as Map<String, dynamic>;
  (old['guests'] as List).first.remove('checkinAt');
  (old['guests'] as List).first.remove('idUnik');
  final parsedOld = parseBackupJson(jsonEncode(old));
  expect(parsedOld.guests.single.checkinAt, isNull);
  expect(parsedOld.guests.single.idUnik, isNull);
});
```
Di `test/repository_test.dart` tambah tes `restoreFromBackup` yang mempertahankan `idUnik` dan `checkinAt` setelah backup → restore.

- [ ] **Step 2: Jalankan tes untuk memastikan gagal**

Run: `flutter test --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn test/database_migration_test.dart test/backup_service_test.dart test/repository_test.dart`
Expected: FAIL (compile error `checkinAt`/`idUnik` belum ada).

- [ ] **Step 3: Implementasi**

- `app_database.dart`: tambah `IntColumn get checkinAt => integer().nullable()();` di `Guests`; `schemaVersion => 6`; di `onUpgrade` tambah `if (from <= 5 && to >= 6) { await m.addColumn(guests, guests.checkinAt); }`.
- Jalankan `flutter pub run build_runner build --delete-conflicting-outputs`.
- `guest.dart`: tambah `final DateTime? checkinAt;` (opsional di constructor), mapping `fromDrift` (`guest.checkinAt == null ? null : DateTime.fromMillisecondsSinceEpoch(guest.checkinAt!)`), `toDrift` (`checkinAt: checkinAt?.millisecondsSinceEpoch`), ikutkan di `==`/`hashCode`/`toString`.
- `backup_service.dart`: `buildBackupJson` tulis `'idUnik': g.idUnik, 'checkinAt': g.checkinAt`; `parseBackupJson` baca `idUnik` (String? jika String dan tidak kosong) dan `checkinAt` (int?); `formatVersion` tetap 1.
- `restoreFromBackup`: sertakan `idUnik: Value<String?>(g.idUnik)` dan `checkinAt: Value<int?>(g.checkinAt)` di `GuestsCompanion.insert`.

- [ ] **Step 4: Jalankan tes, pastikan PASS**

Run sama seperti Step 2. Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/data/database/app_database.dart lib/data/database/app_database.g.dart lib/domain/models/guest.dart lib/core/utils/backup_service.dart lib/data/repositories/guest_repository.dart test/database_migration_test.dart test/backup_service_test.dart test/repository_test.dart
git commit -m "feat(db): schema v6 checkinAt + backup/restore idUnik"
```

---

### Task 2: Repository check-in, merge, upsert & statistik waktu

**Files:**
- Modify: `lib/data/repositories/guest_repository.dart`
- Test: `test/checkin_sync_repository_test.dart` (baru)

**Interfaces:**
- Consumes: Task 1 (`GuestModel.checkinAt`, kolom `checkinAt`).
- Produces (semua di `guest_repository.dart`):
```dart
sealed class CheckInResult {}
class CheckInSuccess extends CheckInResult { final GuestModel guest; CheckInSuccess(this.guest); }
class CheckInAlready extends CheckInResult { final GuestModel guest; CheckInAlready(this.guest); }
class CheckInNotFound extends CheckInResult { final QrPayload payload; CheckInNotFound(this.payload); }
class MergeResult { final int added; final int updated; final int unchanged; const MergeResult({required this.added, required this.updated, required this.unchanged}); }

Future<CheckInResult> checkInByPayload(QrPayload payload);
Future<MergeResult> mergeGuests(List<GuestModel> incoming);
```
- `upsertFromQr` mengisi `checkinAt = now` saat insert dengan `kehadiran == true`, atau saat update yang membuat `kehadiran == true` pada baris yang `checkinAt == null`; tidak menimpa `checkinAt` yang sudah ada.
- `getStats` (`todayCount`, `thisWeekCount`), `getPeakHour`, `getHourlyScanCounts` memakai waktu efektif `COALESCE(checkin_at, scanned_at)`.

- [ ] **Step 1: Tulis tes yang gagal** di `test/checkin_sync_repository_test.dart`

Setup sama seperti `repository_test.dart` (`AppDatabase.forTesting(NativeDatabase.memory())`, `GuestRepository(database)`). Tes:
```dart
group('checkInByPayload', () {
  test('menandai hadir dan mengisi checkinAt tanpa mengubah scannedAt', () async { /* seed via upsertFromQr kehadiran:false, set scannedAt tetap; panggil checkInByPayload; expect CheckInSuccess, guest.kehadiran true, guest.checkinAt != null, guest.scannedAt == scannedAt lama */ });
  test('sudah hadir mengembalikan CheckInAlready tanpa menimpa checkinAt', () async { /* seed hadir true dengan checkinAt 1000; panggil lagi; expect CheckInAlready, checkinAt tetap 1000 */ });
  test('tidak ditemukan mengembalikan CheckInNotFound tanpa insert', () async { /* payload id tak ada; expect CheckInNotFound dan repository.count() == 0 */ });
  test('mencocokkan lewat idUnik lalu fallback qrPayload', () async { /* dua kasus */ });
});
group('mergeGuests', () {
  test('menambah tamu baru dengan waktu asli dipertahankan', () async { /* added=1, update=0, unchanged=0; cek scannedAt/createdAt/checkinAt */ });
  test('mengisi field kosong dan tidak menimpa field terisi', () async { /* lokal instansi '' dianggap kosong; instansi terisi dipertahankan; nama kosong diisi */ });
  test('kehadiran true menang dan checkinAt paling awal dipertahankan', () async { /* lokal hadir false checkinAt null + incoming hadir true checkinAt 2000 -> hadir true checkinAt 2000; lokal checkinAt 1000 + incoming 2000 -> tetap 1000 */ });
  test('idempoten: merge dua kali tidak mengubah apa pun di run kedua', () async { /* run kedua added=0 updated=0 unchanged=n */ });
  test('cocok via idUnik meski qrPayload berbeda', () async { /* lokal idUnik U1 qrPayload A; incoming idUnik U1 qrPayload B -> tidak insert baru, count tetap 1 */ });
  test('tidak menghapus tamu yang tidak ada di incoming', () async { /* count tetap */ });
});
group('upsertFromQr checkinAt', () {
  test('insert hadir true mengisi checkinAt; simpan ulang hadir tidak menimpa checkinAt', () async { /* */ });
  test('update kehadiran false->true mengisi checkinAt', () async { /* */ });
});
group('statistik waktu', () {
  test('todayCount memakai checkinAt hari ini walau scannedAt minggu lalu', () async { /* seed scannedAt 7 hari lalu, checkinAt sekarang; todayCount == 1 */ });
  test('data lama checkinAt null memakai scannedAt', () async { /* */ });
  test('getHourlyScanCounts dan getPeakHour memakai checkinAt ?? scannedAt', () async { /* scannedAt jam 9, checkinAt jam 14 -> hitungan di jam 14 */ });
});
```

- [ ] **Step 2: Jalankan tes, pastikan FAIL**

Run: `flutter test --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn test/checkin_sync_repository_test.dart`
Expected: FAIL (kelas/fungsi belum ada).

- [ ] **Step 3: Implementasi di `guest_repository.dart`**

- Helper privat `Future<Guest?> _findExisting(QrPayload payload)`: cari by `idUnik` jika non-empty; jika null, cari by `qrPayload` (`payload.toJson()`).
- `checkInByPayload`: pakai `_findExisting`. Tidak ada → `CheckInNotFound(payload)`. `existing.kehadiran == true` → `CheckInAlready(GuestModel.fromDrift(existing))`. Selain itu update `kehadiran: Value(true), checkinAt: Value(nowMs)`, kembalikan `CheckInSuccess` dengan model baru (scannedAt lama dipertahankan).
- `upsertFromQr`: saat update, hitung `newKehadiran = payload.kehadiran ?? existing.kehadiran`, `newCheckinAt = (newKehadiran == true && existing.checkinAt == null) ? epochMs : existing.checkinAt`; saat insert, `checkinAt = payload.kehadiran == true ? epochMs : null`; sertakan di `GuestModel` yang dikembalikan.
- `mergeGuests`: dalam `_db.transaction`: untuk tiap incoming, cari existing via `idUnik` incoming (jika non-empty) lalu fallback `qrPayload`. Aturan field persis spec bagian "Aturan merge": `_kosong(s)` = `s == null || s.trim().isEmpty`; `nama`/`instansi`/`noMeja` diisi hanya jika lokal kosong; `customFields` incoming dipakai jika lokal kosong (`{}` dianggap kosong); `kehadiran`: `true` jika salah satu `true`, selain itu lokal (`null` vs `false`: lokal dipertahankan); `checkinAt` = nilai non-null paling awal; `idUnik` diisi jika lokal null; `scannedAt`/`createdAt`/`qrPayload` lokal dipertahankan. Tidak ada perubahan → `unchanged++`; ada → update + `updated++`; baru → insert + `added++`. Kembalikan `MergeResult`.
- Statistik: definisikan `final effectiveTs = CustomExpression<int>('COALESCE(${_db.guests.checkinAt.name}, ${_db.guests.scannedAt.name})');`; pakai di query `todayCount` dan `thisWeekCount`; di `getPeakHour`/`getHourlyScanCounts` tambahkan `_db.guests.checkinAt` ke `addColumns` dan pilih `checkinAt ?? scannedAt`.

- [ ] **Step 4: Jalankan tes baru + `test/repository_test.dart` + `test/providers_test.dart`, pastikan PASS**

- [ ] **Step 5: Commit**

```bash
git add lib/data/repositories/guest_repository.dart test/checkin_sync_repository_test.dart
git commit -m "feat(repo): check-in cepat, merge sinkron, statistik berbasis checkinAt"
```

---

### Task 3: Protokol sinkron murni

**Files:**
- Create: `lib/core/utils/sync_protocol.dart`
- Test: `test/sync_protocol_test.dart`

**Interfaces:**
- Consumes: `GuestModel` (Task 1).
- Produces:
```dart
String encodeSyncPayload(Iterable<GuestModel> guests);
List<GuestModel> decodeSyncPayload(String json); // GuestModel dengan id: 0
String encodePairingQr({required List<String> ips, required int port, required String token});
class PairingInfo { final List<String> ips; final int port; final String token; const PairingInfo({required this.ips, required this.port, required this.token}); }
PairingInfo decodePairingQr(String raw);
```

- [ ] **Step 1: Tulis `test/sync_protocol_test.dart` (gagal)**

Tes: roundtrip `encodeSyncPayload`/`decodeSyncPayload` mempertahankan semua field (`qrPayload, nama, instansi, noMeja, kehadiran, idUnik, customFields, scannedAt, createdAt, checkinAt`); payload bukan `hadir_sync`/versi salah/guest field wajib hilang → `FormatException`; `decodeSyncPayload` membuang `qrPayload` duplikat atau menolak (pilih: tolak dengan `FormatException`); roundtrip `encodePairingQr`/`decodePairingQr` dengan `ips: ['192.168.43.1','10.0.0.5']`, `port: 45678`, `token: 'abc'`; QR acak / QR tamu biasa → `FormatException`; `ips` kosong → `FormatException`.

- [ ] **Step 2: Jalankan tes, pastikan FAIL**

Run: `flutter test test/sync_protocol_test.dart`

- [ ] **Step 3: Implementasi `sync_protocol.dart`**

Format payload sync: `{"format":"hadir_sync","v":1,"guests":[{...}]}` dengan field guest sama seperti backup + `idUnik` + `checkinAt`; customFields disimpan sebagai string JSON (`g.customFields == null ? '{}' : jsonEncode(g.customFields)`). Format QR: `{"type":"hadir_sync","v":1,"ips":[...],"port":int,"token":String}`. Validasi ketat tipe field; lempar `FormatException` berpesan Indonesia.

- [ ] **Step 4: Jalankan tes, pastikan PASS**

- [ ] **Step 5: Commit**

```bash
git add lib/core/utils/sync_protocol.dart test/sync_protocol_test.dart
git commit -m "feat(sync): protokol payload & QR pairing murni"
```

---

### Task 4: `SyncService` (host HTTP lokal + join)

**Files:**
- Create: `lib/core/services/sync_service.dart`
- Modify: `lib/core/providers.dart` (tambah `syncServiceProvider`)
- Test: `test/sync_service_test.dart`

**Interfaces:**
- Consumes: `GuestRepository.mergeGuests`, `GuestRepository.getAll`, `encodeSyncPayload`, `decodeSyncPayload`, `encodePairingQr`, `decodePairingQr`, `PairingInfo`.
- Produces:
```dart
class SyncException implements Exception { final String message; const SyncException(this.message); }

class SyncHostSession {
  final String qrData;
  final List<String> ips;
  final int port;
  final Stream<MergeResult> results;
  Future<void> stop();
}

class SyncService {
  SyncService(this._repo); // GuestRepository
  Future<SyncHostSession> startHost({List<String>? ipsOverride, InternetAddress? bindAddress});
  Future<MergeResult> joinWithQr(String rawQr);
  Future<void> stop();
}
```

- [ ] **Step 1: Tulis `test/sync_service_test.dart` (gagal)**

Dengan `AppDatabase.forTesting(NativeDatabase.memory())` dan dua `GuestRepository` terpisah (db A, db B):
```dart
test('host + join menukar data dua arah dan kedua sisi sama', () async {
  // seed A: tamu1 hadir checkinAt 1000; seed B: tamu2 hadir checkinAt 2000, tamu1 belum hadir
  // host = SyncService(repoA); session = await host.startHost(ipsOverride: ['127.0.0.1'], bindAddress: InternetAddress.loopbackIPv4);
  // joiner = SyncService(repoB); result = await joiner.joinWithQr(session.qrData);
  // expect(result.added + result.updated > 0); kedua repo count == 2; tamu1 hadir & checkinAt == 1000 di keduanya
  // await session.stop(); await host.stop(); await joiner.stop();
});
test('token salah ditolak 401 tanpa mengubah DB', () async {
  // kirim POST manual ke http://127.0.0.1:<port>/sync dengan X-Sync-Token salah; expect status 401; DB host tidak berubah
});
test('host menerima join kedua dan event results mengalir', () async {
  // join pertama, lalu ubah data di B dan join lagi; results mencatat tiap join; data terbaru ikut
});
test('QR bukan pairing / koneksi ditolak memberi SyncException berpesan jelas', () async {
  // joinWithQr('{"id":"x"}') -> SyncException; join ke port tertutup -> SyncException
});
test('stop menutup server sehingga koneksi berikutnya gagal', () async { /* */ });
```
Gunakan timeout `Timeout(Duration(seconds: 10))` pada tes jaringan.

- [ ] **Step 2: Jalankan tes, pastikan FAIL**

Run: `flutter test test/sync_service_test.dart`

- [ ] **Step 3: Implementasi `sync_service.dart`**

- `startHost`: bind `HttpServer.bind(bindAddress ?? InternetAddress.anyIPv4, 0)`; `ips` = `ipsOverride` ?? IPv4 non-loopback dari `NetworkInterface.list(type: InternetAddressType.IPv4)`, loopback hanya dipakai bila override; urutkan: `192.168.` dulu, lalu `10.`, lalu `172.16–31.`, lalu lainnya; jika kosong → `SyncException('Nyalakan hotspot dulu')`. Token: 16 byte `Random.secure()` → base64Url tanpa padding. QR via `encodePairingQr`. Listener: hanya `POST /sync`; header `X-Sync-Token` tidak cocok → 401 `{'error':'token'}`; body > 10 MB → 413; decode gagal → 400; sukses: `final incoming = decodeSyncPayload(body); final r = await _repo.mergeGuests(incoming); final snapshot = await _repo.getAll();` balas 200 `encodeSyncPayload(snapshot)`; tambahkan `r` ke `StreamController<MergeResult>.broadcast()`. `stop()` menutup server dan controller.
- `joinWithQr`: `decodePairingQr`, untuk tiap `ip` di `info.ips`: buat `HttpClient()..connectionTimeout = Duration(seconds: 2)`, `POST` ke `http://$ip:${info.port}/sync`, header token, tulis `encodeSyncPayload(await _repo.getAll())`; timeout respons 15 dtk; status 200 → decode → `_repo.mergeGuests` → kembalikan; selain itu lempar `SyncException` sesuai status (401: 'Token sinkronisasi ditolak'); error koneksi lanjut ke IP berikutnya; setelah semua gagal → `SyncException('Tidak bisa terhubung ke HP tuan rumah. Pastikan kedua HP satu hotspot dan menu Tuan Rumah masih terbuka.')`. `stop()` menutup client yang dibuat.
- `providers.dart`: `final syncServiceProvider = Provider<SyncService>((ref) => SyncService(ref.watch(guestRepositoryProvider)));`

- [ ] **Step 4: Jalankan tes, pastikan PASS**

- [ ] **Step 5: Commit**

```bash
git add lib/core/services/sync_service.dart lib/core/providers.dart test/sync_service_test.dart
git commit -m "feat(sync): host HTTP lokal + join via QR pairing"
```

---

### Task 5: Layar check-in cepat + akses dari Beranda

**Files:**
- Create: `lib/presentation/widgets/checkin_result_card.dart`
- Create: `lib/presentation/screens/checkin_screen.dart`
- Modify: `lib/core/router/app_router.dart`
- Modify: `lib/presentation/screens/home_screen.dart`
- Modify: `lib/core/constants/app_strings.dart`
- Test: `test/checkin_screen_test.dart`

**Interfaces:**
- Consumes: `checkInByPayload`, `CheckInSuccess`/`CheckInAlready`/`CheckInNotFound`, `statsProvider`, `invalidateGuestLists`, `QrPayload.fromJson`.
- Produces: rute `/checkin`; widget `CheckinResultCard({required CheckInResult result, required VoidCallback onContinue, required VoidCallback onRegister})`; screen `CheckinScreen({PermissionRequester? permissionRequester, CameraControllerFactory? controllerFactory})` dengan typedef yang sama seperti `scan_screen.dart`.

- [ ] **Step 1: Tulis `test/checkin_screen_test.dart` (gagal)**

- Widget test `CheckinResultCard` untuk tiga state: `CheckInSuccess` menampilkan nama, instansi, meja, teks `Hadir • HH:mm` dan latar hijau; `CheckInAlready` dengan `checkinAt` menampilkan `Sudah check-in • HH:mm` dan latar kuning/amber; `CheckInAlready` dengan `checkinAt == null` menampilkan `Sudah check-in` tanpa jam; `CheckInNotFound` menampilkan tombol `Daftarkan Tamu` dan `Lanjut Scan` serta memanggil callback-nya.
- Widget test `CheckinScreen` (permission granted + fake scanner controller seperti `scan_screen_lifecycle_test.dart`): app bar menampilkan `Check-in`; lifecycle paused→stop, resumed→start; provider di-override dengan repository in-memory berisi satu tamu.

- [ ] **Step 2: Jalankan tes, pastikan FAIL**

Run: `flutter test --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn test/checkin_screen_test.dart`

- [ ] **Step 3: Implementasi**

- `app_strings.dart`: tambah grup `checkin*` (judul `'Check-in'`, label `'Check-in Cepat'`, pesan tombol, dll.) dan `sync*` untuk Task 6.
- `checkin_result_card.dart`: kartu besar berwarna (hijau `Colors.green.shade600` untuk sukses, amber untuk sudah hadir, merah untuk tidak ditemukan), teks putih, `HapticFeedback.heavyImpact()` untuk sukses / `mediumImpact()` untuk sudah hadir / `vibrate()` untuk tidak ditemukan di `initState` kartu (atau dari screen setelah hasil didapat — pilih screen agar widget card mudah diuji tanpa getaran); jam format `HH:mm` via `DateFormat('HH:mm')`.
- `checkin_screen.dart`: `ConsumerStatefulWidget`; minta izin kamera + buat controller seperti `ScanScreen`; `onDetect`: abaikan jika `_result != null`; `QrPayload.fromJson(rawValue)` (menangani dekripsi); panggil `ref.read(guestRepositoryProvider).checkInByPayload(payload)`; simpan hasil di state + stop kamera + getar + `invalidateGuestLists()`; sukses/sudah hadir: timer 2 dtk lalu `_resume()` (clear hasil, start kamera); tidak ditemukan: tunggu tombol. Tombol `Daftarkan Tamu`: stop kamera, `await context.push('/form', extra: {'qrPayload': payload})`, lalu `ref.invalidateGuestLists()` dan `_resume()`. App bar: judul `Check-in`, counter `Hadir X / Y` dari `ref.watch(statsProvider)` (tampilkan `-` saat loading), aksi flash & ganti kamera seperti `ScanScreen`. Saat dispose: batalkan timer, stop/remove observer, dispose controller.
- `app_router.dart`: `GoRoute(path: '/checkin', parentNavigatorKey: rootNavigatorKey, builder: (_, __) => const CheckinScreen())`.
- `home_screen.dart`: ganti FAB tunggal dengan `Row(mainAxisSize: MainAxisSize.min, children: [FloatingActionButton.extended(onPressed: () => context.push('/checkin'), icon: Icon(Icons.how_to_reg), label: Text('Check-in')), SizedBox(width: 12), FloatingActionButton.extended(... 'Scan QR' existing)])`.

- [ ] **Step 4: Jalankan tes baru + `test/scan_screen_lifecycle_test.dart` + `test/widget_test.dart`, pastikan PASS**

- [ ] **Step 5: Commit**

```bash
git add lib/presentation/widgets/checkin_result_card.dart lib/presentation/screens/checkin_screen.dart lib/core/router/app_router.dart lib/presentation/screens/home_screen.dart lib/core/constants/app_strings.dart test/checkin_screen_test.dart
git commit -m "feat(checkin): layar check-in cepat dengan umpan balik dan counter hadir"
```

---

### Task 6: Layar Sinkronisasi Data + akses dari Lainnya

**Files:**
- Create: `lib/presentation/screens/sync_screen.dart`
- Modify: `lib/core/router/app_router.dart`
- Modify: `lib/presentation/screens/more_screen.dart`
- Test: `test/sync_screen_test.dart`
- Modify: `android/app/src/main/AndroidManifest.xml`

**Interfaces:**
- Consumes: `syncServiceProvider`, `SyncHostSession`, `PairingInfo`/`decodePairingQr`? (screen hanya pakai service + `qr_flutter`), `invalidateGuestLists`.
- Produces: rute `/sync`; tile `Sinkronisasi Data` di Lainnya; izin `INTERNET`.

- [ ] **Step 1: Tulis `test/sync_screen_test.dart` (gagal)**

Widget test `SyncScreen` dalam `ProviderScope` + `MaterialApp`: awal menampilkan dua pilihan `Tuan Rumah` dan `Gabung` beserta penjelasan singkat; memilih `Tuan Rumah` menampilkan panduan "Nyalakan hotspot" dan tombol `Mulai` (tanpa memanggil jaringan — gunakan override provider `syncServiceProvider` dengan fake yang mengembalikan `SyncHostSession` berisi `qrData` QR pairing valid dan `results` stream kosong); memilih `Gabung` menampilkan layar scan kamera (permission granted + fake controller) dan tombol kembali ke pilihan.

- [ ] **Step 2: Jalankan tes, pastikan FAIL**

Run: `flutter test test/sync_screen_test.dart`

- [ ] **Step 3: Implementasi**

- `sync_screen.dart`: `ConsumerStatefulWidget`; state mode `none|host|join`. Layar pilihan: dua `Card` berisi judul + deskripsi + tombol. Mode host: teks panduan hotspot + tombol `Mulai` → `session = await ref.read(syncServiceProvider).startHost()`, tampilkan `QrImageView(data: session.qrData, size: 240)` (package `qr_flutter`), daftar alamat `ip:port`, status "Menunggu HP lain…"; listen `session.results` → tampilkan ringkasan terakhir "Tambah X · Perbarui Y · Tetap Z" dan `ref.invalidateGuestLists()`; `dispose` → `session?.stop()`. Mode join: kamera (pola `ScanScreen`: izin, controller, lifecycle, flash) → saat QR terdeteksi stop kamera, `await ref.read(syncServiceProvider).joinWithQr(raw)`, tampilkan ringkasan + `invalidateGuestLists()`, atau `SyncException` → kartu error + tombol `Coba Lagi`; `dispose` → `controller?.dispose()`. App bar: judul `Sinkronisasi Data`, tombol kembali ke pilihan saat di mode host/join.
- `app_router.dart`: rute `/sync` full-screen.
- `more_screen.dart`: tambah `_buildSectionHeader(context, 'Sinkronisasi')` + `Card(ListTile(leading: Icon(Icons.sync), title: Text('Sinkronisasi Data'), subtitle: Text('Tukar data tamu antar HP lewat hotspot'), trailing: chevron, onTap: () => context.push('/sync')))` sebelum bagian Bantuan.
- `AndroidManifest.xml`: tambah `<uses-permission android:name="android.permission.INTERNET" />`.

- [ ] **Step 4: Jalankan tes baru + `test/extracted_widgets_test.dart`, pastikan PASS**

- [ ] **Step 5: Commit**

```bash
git add lib/presentation/screens/sync_screen.dart lib/core/router/app_router.dart lib/presentation/screens/more_screen.dart android/app/src/main/AndroidManifest.xml test/sync_screen_test.dart
git commit -m "feat(sync): layar tuan rumah/gabung dengan QR pairing dan hotspot"
```

---

### Task 7: Dokumentasi & verifikasi akhir

**Files:**
- Modify: `AGENTS.md`

- [ ] **Step 1: Update dokumentasi**

- `AGENTS.md`: schema v6 (`checkinAt`), rute `/checkin` & `/sync`, file baru (`checkin_screen.dart`, `sync_screen.dart`, `checkin_result_card.dart`, `sync_protocol.dart`, `sync_service.dart`), izin `INTERNET`, aturan merge & check-in cepat, `sync_protocol.dart` wajib murni. Catatan singkat alur sinkronisasi 3–4 HP (satu host, semua join ke hotspot host, putaran join akhir).

- [ ] **Step 2: Verifikasi penuh**

Run:
```bash
dart format .
flutter analyze
flutter test --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn
```
Expected: format tidak mengubah file tak terkait, analyze tanpa issue, semua tes PASS.

- [ ] **Step 3: Commit**

```bash
git add AGENTS.md
git commit -m "docs: perbarui AGENTS.md untuk check-in cepat & sinkronisasi P2P"
```
