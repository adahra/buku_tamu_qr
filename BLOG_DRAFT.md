# BLOG_DRAFT.md

## Metadata Blog

- **Meta Description:** Cerita pribadi ngoding aplikasi registrasi tamu QR Code dengan Flutter, Drift, dan Riverpod — offline-first, tanpa server, deteksi duplakat, dan ekspor CSV/PDF QR.
- **Kata Kunci Utama:** Flutter, Drift, QR Code, offline-first, registrasi tamu, Riverpod, AES-256, SQLite
- **Estimasi Waktu Baca:** 7 menit

---

## 3 Opsi Judul

1. **Ngoding Aplikasi Registrasi Tamu QR Code Tanpa Server: Cerita Flutter Offline-First**
2. **Dari Scan QR hingga PDF: Ngopi Sambil Bahas Arsitektur Aplikasi Hadir**
3. **Kenapa Saya Pilih Offline-First untuk Registrasi Tamu: Beberapa Pelajaran dari Proyek Hadir**

---

## Sudut Pandang Cerita

Devlog gaya curhat: mulai dari masalah nyata, sambil ngopi, hingga solusi yang akhirnya jadi aplikasi Hadir. Lebih personal dan less formal.

---

## Draf Artikel

### Hook

Antre manual di acara, buku tamu kertas yang selalu hilang, dan data yang nanti harus diketik ulang ke spreadsheet — saya sering lihat ini di banyak acara offline. Solusi bawaan orang biasanya bikin aplikasi dengan backend server, API, dan database di cloud.

Tapi, apa kalau acara di daerah tanpa sinyal? Atau malas mikirin peliatan server?

Ini cerita bagaimana saya bikin **Hadir**: aplikasi registrasi tamu berbasis QR Code yang berjalan sepenuhnya offline di Android. Tanpa server, tanpa internet, semua data nyimpen di SQLite di dalam hp.

---

### 1. Masalah yang Mau Saya Pecahkan

Pengelola acara butuh cara cepat catat kehadiran tamu. Buku kertas manual sering salah, susah dicari, dan repot diekspor. Solusi online butuh sinyal dan infrastruktur server yang ribet dirawat.

Jadi yang saya butuhin:
- Scan QR Code yang isinya data tamu (nama, instansi, nomor meja, status kehadiran)
- Formulir yang otomatis terisi dari hasil scan
- Deteksi duplakat biar satu tamu nggak terdaftar dua kali
- Ekspor ke CSV dan PDF buat cetak daftar tamu atau badge
- Semua jalan offline di Android

---

### 2. Bagaimana Saya Bikinnya

Arsitektur saya simpel: **presentation → domain → data**. State management dan DI pake **Riverpod**, database SQLite pake **Drift** sebagai ORM.

#### Alur Data Utama

```
QR Scan → (dekripsi kalau terenkripsi) → QrPayload.fromJson()
→ FormScreen (pre-filled) → validasi → GuestRepository.upsertFromQr()
→ Drift insert (onConflict: return existing) → pop → invalidate providers
```

#### Model Domain: QrPayload

Payload QR itu JSON dengan field `id` (wajib), `nama`, `instansi`, `noMeja`, `kehadiran`, dan `customFields`. `QrPayload` nangani parsing yang tolerant: field yang hilang jadi null, JSON invalid melempar `FormatException`.

```dart
class QrPayload {
  final String id;
  final String? nama;
  final String? instansi;
  final String? noMeja;
  final bool? kehadiran;
  final Map<String, dynamic>? customFields;

  QrPayload({
    required this.id,
    this.nama,
    this.instansi,
    this.noMeja,
    this.kehadiran,
    this.customFields,
  });

  /// Encrypts the JSON payload with AES-256 for QR code generation.
  String toQrString() => QrCrypto.encrypt(toJson());

  bool get isValid => id.isNotEmpty;
}
```

#### Enkripsi Payload QR (AES-256-CBC)

Payload bisa disimpan plain JSON atau terenkripsi. Enkripsi pake `package:encrypt` mode CBC, IV acak, outputnya `<ivBase64>:<cipherBase64>`. Deteksi apakah terenkripsi atau plain JSON dilakukan sebelum parsing.

```dart
class QrCrypto {
  static final Key _key = Key.fromUtf8('BukuTamuQR_2026_SecretKey_32Byte');
  static final Encrypter _encrypter = Encrypter(AES(_key, mode: AESMode.cbc));

  static String encrypt(String plainText) {
    final iv = IV.fromSecureRandom(16);
    final encrypted = _encrypter.encrypt(plainText, iv: iv);
    return '${iv.base64}:${encrypted.base64}';
  }

  static String decrypt(String payload) {
    final parts = payload.trim().split(':');
    if (parts.length != 2) {
      throw const FormatException('Invalid encrypted QR payload format');
    }
    final iv = IV.fromBase64(parts[0]);
    final encrypted = Encrypted.fromBase64(parts[1]);
    return _encrypter.decrypt(encrypted, iv: iv);
  }
}
```

#### Database: Drift + SQLite

Tabel `guests` punya constraint `UNIQUE` di kolom `qr_payload` — ini kunci deteksi duplikat. Timestamps disimpan sebagai epoch milliseconds (Integer), bukan kolom DateTime bawaan.

```dart
class Guests extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get qrPayload => text().unique()();
  TextColumn get nama => text()();
  TextColumn get instansi => text().nullable()();
  TextColumn get noMeja => text().nullable()();
  BoolColumn get kehadiran => boolean().nullable()();
  IntColumn get scannedAt => integer()();
  IntColumn get createdAt => integer()();
  TextColumn get customFields => text().withDefault(const Constant('{}'))();
}
```

Schema udah lewat 3 versi migrasi:
- v1 → v2: nambah kolom `customFields`
- v2 → v3: nambah kolom `kehadiran`

#### Repository: Deteksi Duplakat via Upsert

`GuestRepository.upsertFromQr` cek apakah `qrPayload` sudah ada di database. Kalau ada, datanya diupdate dan ditandai duplikat. Kalau baru, dimasukkan.

```dart
Future<({GuestModel guest, bool isDuplicate})> upsertFromQr(
  QrPayload payload,
) async {
  // cek existing by qrPayload unique → return existing atau insert baru
}
```

#### State Management: Riverpod

Semua provider saya bikin di satu file aja: `core/providers.dart`. `filteredGuestListProvider` itu `FutureProvider.family` yang terima `FilterParams` buat search, filter, dan pagination. `statsProvider` otomatis refresh kalau data tamu berubah karena dia `watch` `guestListProvider`.

```dart
final filteredGuestListProvider =
    FutureProvider.family<List<GuestModel>, FilterParams>((ref, params) {
      final repo = ref.watch(guestRepositoryProvider);
      return repo.getFiltered(params);
    });
```

#### Navigasi: GoRouter

Pake `StatefulShellRoute` dengan `IndexedStack` buat bottom bar, plus route tambahan (`/form`, `/csv-import`, `/guest-detail`, `/badge-designer`, `/scan`) dengan `parentNavigatorKey` biar layar scan bisa full-screen.

#### Ekspor: CSV dan PDF QR

CSV diekspor dengan header `id,nama,instansi,no_meja,scanned_at` dan dibagikan lewat `share_plus`. PDF QR digenerate pake `package:pdf` format A4, grid 2×3 (6 QR per halaman), tiap kartu ada QR code, nama, instansi, dan nomor meja.

---

### 3. Beberapa Pelajaran Sambil Ngoding

1. **Offline-first itu keputusan produk, nggak cuma teknis.** Tanpa server dan API, aplikasi jalan dimana aja, bahkan area tanpa sinyal. Biaya infrastruktur jadi nol.

2. **Constraint database itu alat deteksi duplakat terbaik.** Biarin SQLite yang nangani `UNIQUE` di `qr_payload`, biar nggak perlu logika duplikasi berlebihan di aplikasi.

3. **Migrasi schema harus direncanakan awal.** Drift bikin migrasi versi schema (v1→v2→v3) gampang tanpa kehilangan data lama.

4. **State management terpusat bikin debugging lebih enak.** Satu file providers + pola invalidate setelah mutasi, UI selalu sinkron sama data terbaru.

5. **Enkripsi payload QR nambah lapisan privasi.** Data tamu nggak bisa dibaca cuma dengan scan QR. Cuma aplikasi yang punya kunci yang bisa dekripsi.

---

### 4. Kesimpulan

Hadir buktiin kalau aplikasi registrasi acara nggak selalu butuh backend. Pake Flutter, Drift, Riverpod, dan enkripsi AES-256, kita bisa bikin solusi offline-first yang handal, gampang dikembangkan, dan siap dipakai di lapangan.

Aplikasi ini masih dikembangkan. Fitur terbaru: search dan filter kustom, halaman statistik kehadiran, dan desainer badge dengan ekspor PDF.

Kalian juga ngoding aplikasi offline-first atau sering ngelola acara? Cerita pengalaman kalian di komentar yuk.

---

## Bonus: Draf Promosi Media Sosial

Thread ringkasan siap copas:

1/ Bikin aplikasi registrasi tamu QR Code tanpa server — cerita Hadir, aplikasi Flutter Android yang 100% offline. Semua data di SQLite lokal, nggak butuh internet, nggak butuh backend. 📱🇮🇩

2/ Alurnya simpel: scan QR → json masuk form → simpan database → deteksi duplakat otomatis lewat UNIQUE constraint. Nggak ada tamu yang daftar dua kali.

3/ Payload QR bisa dienkripsi AES-256-CBC. Cuma aplikasi dengan kunci yang bisa baca datanya. Privasi tamu terjamin.

4/ Ekspor data ke CSV atau generate PDF QR (grid 2×3, 6 kode per halaman A4) buat cetak badge atau daftar tamu.

5/ Arsitektur: Riverpod buat state management, Drift buat SQLite, GoRouter buat navigasi. Satu file providers, UI selalu sinkron setelah tiap mutasi.

6/ Pelajaran besar: offline-first itu keputusan produk, nggak cuma teknis. Tanpa server, biaya infra nol dan aplikasi jalan dimana aja.

Coba sendiri: github.com/adahra/buku_tamu_qr
#Flutter #Android #OfflineFirst #QRCode #Drift #Riverpod #RegistrasiTamu