# Menu Alat — Konversi CSV & Ekstraksi Gambar Kartu (Design)

**Status:** approved · **Tanggal:** 2026-12-15 · **App:** Hadir (`id.hadir.app`)
**Menggantikan (untuk pemakaian di perangkat):** skrip `tool/convert_seating_to_import.dart` dan `tool/ekstrak_gambar.py`

## Tujuan

Dua pekerjaan yang sekarang hanya bisa lewat skrip di komputer masuk ke aplikasi Android, offline, di bawah menu **Lainnya → Alat**:

1. **Konversi CSV** — ubah daftar tempat duduk (susunan blok `MEJA n`) atau CSV apa pun menjadi CSV impor Hadir (`id,nama,instansi,noMeja,kehadiran`), tanpa menyentuh DB.
2. **Ekstraksi gambar kartu** — potong PDF berisi banyak kartu (mis. `tool/83e-11f1-9014-af24f9360c92.pdf`, 176 kartu) menjadi satu JPG per kartu, lalu bagikan atau simpan ke folder pilihan user.

## Kondisi awal (fakta kode, diverifikasi 2026-12-15)

- `tool/ekstrak_gambar.py` (PyMuPDF): deteksi kotak bergaris putus-putus via `page.get_drawings()` bila ada, fallback grid 2×5; render `get_pixmap(dpi=250, clip=…)`; nama file dari teks di dalam kotak (`inside[0]`); `hasil_kartu/` berisi **176** JPG bernama `kartu_NNN_NAMABERSIH.jpg`.
- `tool/convert_seating_to_import.dart`: grup kolom tiap 4; `meja = int.parse(cell.replaceAll('MEJA ',''))`; `id = 'MEJA$meja$position$rowNum'` dengan `L ≤10`, `M ≤20`, `R >20`; `noMeja = 'MEJA $meja'`; `kehadiran = 'Tidak'`; berhenti pada baris kosong atau header `MEJA` berikutnya. Keluaran patokan ada di `tool/import_ready.csv` (`MEJA1L1,RINA SUSILOWATI,COMPUTA,MEJA 1,Tidak`).
- `pubspec.yaml` sudah punya `csv ^8.0.0`, `file_picker ^13.4.1`, `share_plus ^13.3.1`, `image ^4.13.1` (dipakai printer thermal), `path_provider ^2.1.0`. **Tidak ada** renderer PDF dan **tidak ada** penulis file SAF.
- `lib/core/services/file_service.dart` hanya: `exists`, `readAsBytes`, `writeAsBytes`, `delete`. Tidak ada `createDir`/`listDir`.
- `lib/presentation/screens/import_screen.dart:49-61` memakai `FilePicker.pickFiles` lalu `utf8.decode(bytes)` **tanpa fallback** `latin1` (file Excel lama bisa gagal).
- `lib/core/router/app_router.dart`: semua rute non-shell memakai `parentNavigatorKey: rootNavigatorKey` (baris 63-127, contoh `/printer`). `app_router.dart` adalah satu-satunya tempat rute.
- `lib/presentation/screens/more_screen.dart` (344 baris) sudah memuat 8 `ListTile`.
- **Tidak ada** text layer atau objek vektor PDF yang bisa dibaca dari Dart; render bitmap butuh pdfium.

## Keputusan scope

| Pertanyaan | Keputusan | Alasan |
|---|---|---|
| Jenis konversi CSV | **Keduanya**: deteksi otomatis format seating, fallback mapping kolom manual | Berkas acara nyata berpola seating; berkas lain tetap terpakai tanpa skrip baru |
| Renderer PDF | `pdfrx ^3.7.0` | Aktif dirawat, Android pakai pdfium, API render per halaman jelas; bisa baca text layer kalau nanti nama kartu mau dari teks |
| Tulis ke folder user | `flutter_file_dialog ^3.3.6` (SAF) | `FilePicker.getDirectoryPath()` + `dart:io` gagal `EACCES` di API 29+ untuk folder seperti Download |
| Deteksi batas kartu | **Selokan putih dari hasil render** (pakai `image` yang sudah ada), override baris/kolom di UI | Tidak perlu baca objek vektor PDF; sama-sama tahan terhadap garis putus-putus karena grid dihitung dari ruang kosong antar kartu |
| Nama berkas kartu | Prefix dari user + nomor urut 3 digit, aturan sanitasi seperti skrip | Tanpa OCR; 176 kartu tidak mungkin dinamai manual |
| Keluaran | Folder app + tombol Bagikan (`share_plus`) + tombol Simpan ke folder (SAF) | Share sheet pasti jalan tanpa izin; SAF memenuhi permintaan simpan langsung |
| Menu alat & PIN | Rute `/tools` + 2 sub-rute, **bebas PIN** | Hanya baca/tulis berkas lokal; tidak mengubah DB. Jalur ubah data tetap Impor CSV yang ada |
| Hasil konversi CSV | Hanya berkas + tombol "Buka Impor CSV" | Tidak menduplikasi logika impor DB yang sudah ada |

Ditolak: OCR · pembacaan grid dari garis putus-putus PDF (di luar jangkauan Dart) · konversi `.xlsx` · penulisan DB langsung dari menu alat · indeks berhalaman untuk kartu.

## Arsitektur

| File | Tanggung jawab | Bergantung pada |
|---|---|---|
| `lib/core/utils/csv_converter.dart` | Logika murni: `analyze(rows)` → `CsvFormat.seating`/`.generic`; `convertSeating(rows)`; `convertGeneric(rows, mapping, idPrefix)`; `sanitizePrefix` | `csv` saja |
| `lib/core/utils/card_slicer.dart` | Murni atas `img.Image`: `detectGrid(page, {minFraction, inkThreshold})` → `CardGrid(cols, rows, cutX, cutY)`; `cropCards(page, grid)` → `List<img.Image>`; `isBlank(image)` | `image` |
| `lib/presentation/screens/tools_screen.dart` | Indeks 2 sub-menu | `app_strings`, `go_router` |
| `lib/presentation/screens/csv_convert_screen.dart` | Pilih berkas → deteksi → pratinjau → ekspor/bagikan/simpan | `FilePicker`, `FileService`, `CsvConverter`, `share_plus`, `flutter_file_dialog` |
| `lib/presentation/screens/pdf_card_extract_screen.dart` | Pilih PDF → render (pdfrx) → pratinjau + kontrol grid → potong → progres → keluar | `pdfrx`, `CardSlicer`, `image`, `FileService`, `share_plus`, `flutter_file_dialog` |

`pdf_card_extract_screen.dart` satu-satunya yang menyentuh pdfrx; `card_slicer.dart` hanya menerima `img.Image` sehingga bisa diuji tanpa PDF.

### Contracts

```dart
enum CsvFormat { seating, generic }

class SeatingConversion {
  final List<List<String>> rows;   // sudah termasuk header keluaran
  int get count => rows.length - 1;
}

/// kolom indeks dalam baris sumber; null = tidak dipakai
class ColumnMapping {
  final int nama;
  final int? instansi;
  final int? noMeja;
  final int? kehadiran;
  final String idPrefix;           // dipakai bila sumber tak punya kolom id
}

class CardGrid {
  final int cols, rows;            // 1..N
  final List<double> cutX, cutY;   // koordinat potong, fraksi 0..1
  final bool autoDetected;
}

class SliceResult {
  final List<img.Image> cards;     // urutan: atas→bawah, kiri→kanan
  final int skippedBlank;
}
```

## Alur 1 — Konversi CSV (`/tools/csv-convert`)

1. **Pilih berkas** (`FilePicker`, ext `csv`) → `FileService.readAsBytes` → `utf8.decode`, gagal → `latin1.decode`.
2. **`CsvConverter.analyze`** → `seating` bila ada sel berawalan `MEJA ` dengan pola blok 4 kolom; selain itu `generic`.
3. **Seating** (port 1:1 skrip):

```
untuk tiap baris:
  bila sel[j] (j += 4) berawalan 'MEJA ' → mejas = [n, …]
  baris data sampai baris kosong atau header MEJA berikutnya
  untuk tiap m: base = m*4; lewati bila noUrut/nama kosong atau noUrut bukan angka
  id = 'MEJA$meja$pos$rowNum'  # pos: L ≤10, M ≤20, R >20
  keluaran: [id, nama, instansi, 'MEJA $meja', 'Tidak']
header: id,nama,instansi,noMeja,kehadiran
```
4. **Generic**: dropdown `nama` (wajib), `instansi`, `noMeja`, `kehadiran` (opsional); header case-insensitive; tanpa kolom `id` → `TAMU-001`, `TAMU-002`, … dengan prefix yang bisa diubah.
5. **Pratinjau**: format terdeteksi, total baris, 5 baris pertama. Tombol **Ekspor & Bagikan** (tulis `<appDoc>/Hadir/alat/import_YYYYMMDD_HHMMSSmmm.csv` → `share_plus`), **Simpan ke folder** (`flutter_file_dialog`), **Buka Impor CSV** (`context.push('/csv-import')`).

Berkas CSV keluaran langsung kompatibel dengan importer yang ada (header sama, `kehadiran` menerima `Ya/Tidak`).

## Alur 2 — Ekstraksi Kartu PDF (`/tools/pdf-extract`)

1. **Pilih PDF** → `PdfDocument.openFile(path)` → jumlah halaman.
2. **Render**. Skala = `dpi / 72`; DPI 150/250/300 (default **250**, sama dengan skrip). Deteksi grid berjalan pada bitmap kerja **150 DPI** (cukup untuk mencari selokan, cepat, ~8 MB/halaman A4); pemotongan akhir memakai DPI pilihan user. A4 @250 DPI ≈ 2067×2925 px ≈ 24 MB RGBA — satu halaman sekaligus di memori.
3. **Deteksi grid** (`CardSlicer.detectGrid`, murni):
   1. grayscale; tinta = luminance < 245;
   2. baris/kolom tanpa tinta (toleransi ≤ 0,5% piksel) = selokan;
   3. segmen konten < 8% tinggi/lebar halaman dibuang (membuang judul acara/tanggal di header);
   4. `cols`/`rows` = jumlah segmen; selokan < 2 → fallback **2×5** (sama seperti skrip).
4. **Kontrol di layar**: garis potong di `CustomPainter`, info `2 × 5 · N halaman` (ditambah `(perkiraan)` bila grid hasil fallback), input **baris**, **kolom**, **DPI**, **prefix nama**. Override manual menandai `autoDetected: false` dan menggambar ulang garis potong.
5. **Potong semua**:
```
untuk tiap halaman (urut):
  render @DPI → untuk tiap sel: crop → lewati sel nyaris putih (rata-rata > 250)
  berkas: kartu_<urut 3 digit>_<PREFIX>.jpg     # nomor menerus antar halaman, mulai 001
  PREFIX: sisakan [A-Za-z0-9_ ], spasi → '_', kosong → 'KARTU'
  tujuan: <appDoc>/Hadir/alat/kartu_HHMMSS/
```
   Nomor urut hanya naik untuk kartu yang benar-benar ditulis — sel kosong tidak memakai nomor (skrip lama memakai nomor kotak; beda ini disengaja). Progres `LinearProgressIndicator` "halaman 3/12 · kartu 24/120" + tombol **Batal** (diperiksa antar sel; berkas yang sudah jadi tetap disimpan).
6. **Keluar**: **Bagikan semua** (`share_plus`, daftar `XFile`), **Simpan ke folder** (`flutter_file_dialog`: satu dialog folder, lalu tulis tiap JPG ke URI-nya).

## Error handling

| Kasus | Perilaku |
|---|---|
| CSV/PDF tak terbaca, kosong | Snackbar `Gagal membaca berkas`, layar tetap |
| CSV bukan UTF-8 valid | Fallback `latin1` |
| 0 baris valid | Snackbar `Tidak ada baris valid`, tombol ekspor disabled |
| Kolom `nama` belum dipilih (generic) | Tombol ekspor disabled + teks `Pilih kolom nama dulu` |
| PDF korup / berpassword | Snackbar `Gagal membuka PDF`, kembali ke state awal |
| Render satu halaman gagal | Halaman dilewati & dihitung; ringkasan `120 kartu · 1 halaman dilewati` |
| Tulis berkas gagal | Snackbar memuat path + `debugPrint` |
| Batal di tengah | Berkas jadi tetap disimpan; `Dibatalkan: 40 kartu` |
| User batal di dialog folder SAF | Tidak ada aksi, tanpa error |

## Tes

1. `test/csv_converter_test.dart` — fixture seating mini (2 meja × 3 baris): `MEJA1L1`/`MEJA2L1`, `noMeja 'MEJA 1'`, `kehadiran 'Tidak'`, header tepat; baris kosong sebagai pemutus; header `MEJA` berulang; tanpa MEJA → `generic`; id otomatis `TAMU-001`; `sanitizePrefix`.
2. `test/card_slicer_test.dart` — `img.Image` sintetis: 2×5 kotak gelap + selokan putih → 10 kartu, urutan atas→bawah lalu kiri→kanan; gutter berjitter 1 px; sel kosong dilewati; halaman penuh tinta → fallback 2×5; segmen header tipis dibuang.
3. `test/tools_screen_test.dart` — `/tools` menampilkan 2 sub-menu, nav ke `/tools/csv-convert`.
4. Manual di device dengan `tool/83e-11f1-9014-af24f9360c92.pdf`: harapan **176 kartu**, jumlah sama dengan `tool/hasil_kartu/`. Tidak ada tes otomatis untuk jalur PDF (pdfium tidak jalan di `flutter test` host).

## Gerbang selesai

```bash
dart format --set-exit-if-changed .
flutter analyze   # baseline: info deprecated_member_use material.dart (Flutter 3.50)
flutter test --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn
flutter build apk --debug --dart-define=QR_ENCRYPTION_KEY="$(echo "tambak306" | sha256sum | cut -c1-32)"
```

## Non-goal

- OCR / nama kartu dari teks PDF (jalur upgrade: text layer pdfrx).
- CSV dengan delimiter `;` (locale Excel) belum dideteksi — `csv` membaca 1 kolom; deteksi format manual dan normalisasi delimiter menyusul bila ada keluhan.
- Header seating dengan hanya satu blok `MEJA` (4 kolom) jatuh ke mode generik karena gate butuh ≥2 label; user memilih kolom manual.
- Pembacaan objek vektor PDF; hasil bisa berbeda dari skrip bila jarak antar kartu sangat rapat.
- Konversi `.xlsx`, penulisan DB langsung, batch cetak kartu hasil ekstraksi.

## Risiko

| Risiko | Mitigasi |
|---|---|
| Deteksi selokan meleset pada PDF dengan latar berwarna atau border terisi | Override baris/kolom di UI; fallback 2×5 |
| Memori pada DPI 300 halaman besar | Satu halaman per iterasi; `img.Image` dibuang setelah potong |
| `pdfrx` menambah ukuran APK (pdfium) | Diterima: fitur inti butuh renderer; `--split-per-abi` sudah dipakai |
| Build kini butuh jaringan: `pdfium_dart` mengunduh binary PDFium dari GitHub saat code-asset hook berjalan (`flutter test`, `flutter build apk`)
| Diterima; CI runner punya jaringan. Build offline butuh cache `pdfium` di mesin/CI — dicatat sebagai batasan, bukan bug |