# Detail Tamu per Instansi — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Tap baris satu instansi di Statistik Kehadiran untuk membuka bottom sheet berisi daftar tamu Hadir dan Tidak Hadir instansi tersebut (nama + no. meja).

**Architecture:** Tambah method repository `getGuestsByInstansi` + provider family `instansiGuestsProvider`; ekstrak widget `InstansiDetailSheet`; pasang `InkWell` + `showModalBottomSheet` di baris kartu statistik instansi.

**Tech Stack:** Flutter, Riverpod, Drift, material_ui.

**Spec:** `docs/specs/2026-12-30-detail-instansi-statistik-design.md`

## Global Constraints

- Teks UI Bahasa Indonesia.
- Detail baca saja, tanpa ekspor/cari.
- Kelompok "Tanpa Instansi" berlaku untuk baris dengan `instansi` null/kosong.
- Format kode mengikuti `flutter_lints`; `flutter analyze` harus bersih.
- Tes dijalankan dengan `--dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn` bila perlu.

## Review Focus

- Tamu dengan `kehadiran == null` — masuk ke daftar "Tidak Hadir" (bukan hilang diam-diam), tidak crash.
- Nama instansi dengan huruf besar/kecil berbeda ("PT ABC" vs "pt abc") — tetap dikelompokkan & ditampilkan benar.
- Instansi yang kebetulan bernilai literal "Tanpa Instansi" — tidak error; diperlakukan sebagai kelompok tanpa instansi sesuai pengelompokan yang ada.
- Instansi tanpa tamu hadir / tanpa tamu tidak hadir — masing-masing bagian menampilkan pesan kosong yang jelas.
- Daftar tamu sangat banyak — bottom sheet dapat di-scroll tanpa overflow.

---

### Task 1: Repository `getGuestsByInstansi`

**Files:**
- Modify: `lib/data/repositories/guest_repository.dart`
- Test: `test/repository_test.dart`

**Interfaces:**
- Produces: `Future<List<GuestModel>> GuestRepository.getGuestsByInstansi(String instansi)` — mengembalikan tamu instansi tsb diurutkan `nama` A→Z. `instansi == 'Tanpa Instansi'` → baris dengan `instansi` null/kosong; lainnya cocok case-insensitive.

- [ ] **Step 1: Write the failing tests**

Tambahkan di `test/repository_test.dart` (dalam grup yang sesuai / grup baru):

```dart
group('GuestRepository - getGuestsByInstansi', () {
  Future<void> seed() async {
    await repository.upsertFromQr(
      QrPayload(id: 'X1', nama: 'Zara', instansi: 'PT ABC', kehadiran: true),
    );
    await repository.upsertFromQr(
      QrPayload(id: 'X2', nama: 'Budi', instansi: 'PT ABC', kehadiran: false),
    );
    await repository.upsertFromQr(
      QrPayload(id: 'X3', nama: 'Citra', instansi: 'CV XYZ', kehadiran: true),
    );
    await repository.upsertFromQr(
      QrPayload(id: 'X4', nama: 'Ani', instansi: null, kehadiran: false),
    );
  }

  test('returns guests for matching instansi sorted by nama', () async {
    await seed();
    final result = await repository.getGuestsByInstansi('PT ABC');
    expect(result.map((g) => g.nama).toList(), ['Budi', 'Zara']);
  });

  test('is case-insensitive', () async {
    await seed();
    final result = await repository.getGuestsByInstansi('pt abc');
    expect(result.map((g) => g.nama).toList(), ['Budi', 'Zara']);
  });

  test('Tanpa Instansi returns guests with null or empty instansi', () async {
    await seed();
    final result = await repository.getGuestsByInstansi('Tanpa Instansi');
    expect(result.map((g) => g.nama).toList(), ['Ani']);
  });
});
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/repository_test.dart --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn`
Expected: FAIL — method `getGuestsByInstansi` tidak ditemukan.

- [ ] **Step 3: Implement `getGuestsByInstansi` in `lib/data/repositories/guest_repository.dart`**

Signature: `Future<List<GuestModel>> getGuestsByInstansi(String instansi)`. Query `_db.guests` dengan kondisi: `instansi == 'Tanpa Instansi'` → `instansi.isNull() | instansi.equals('')`; selain itu → `instansi.lower().equals(instansi.toLowerCase())`. Urutkan `OrderingTerm.asc(t.nama)`. Petakan dengan `GuestModel.fromDrift`.

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/repository_test.dart --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/data/repositories/guest_repository.dart test/repository_test.dart
git commit -m "feat: tambah getGuestsByInstansi di repository"
```

---

### Task 2: Provider `instansiGuestsProvider`

**Files:**
- Modify: `lib/core/providers.dart`

**Interfaces:**
- Consumes: `GuestRepository.getGuestsByInstansi`
- Produces: `final instansiGuestsProvider = FutureProvider.family<List<GuestModel>, String>`

- [ ] **Step 1: Add provider di `lib/core/providers.dart`**

```dart
final instansiGuestsProvider =
    FutureProvider.family<List<GuestModel>, String>((ref, instansi) {
      final repo = ref.watch(guestRepositoryProvider);
      return repo.getGuestsByInstansi(instansi);
    });
```

- [ ] **Step 2: Run analyze**

Run: `flutter analyze`
Expected: No issues found.

- [ ] **Step 3: Commit**

```bash
git add lib/core/providers.dart
git commit -m "feat: tambah provider daftar tamu per instansi"
```

---

### Task 3: Bottom sheet detail + tap baris statistik

**Files:**
- Create: `lib/presentation/widgets/instansi_detail_sheet.dart`
- Modify: `lib/presentation/screens/stats_screen.dart`
- Test: `test/instansi_detail_sheet_test.dart`

**Interfaces:**
- Consumes: `instansiGuestsProvider`
- Produces: `class InstansiDetailSheet extends ConsumerWidget` dengan konstruktor `const InstansiDetailSheet({super.key, required this.instansi})`, field `final String instansi`.

- [ ] **Step 1: Write failing widget test**

Buat `test/instansi_detail_sheet_test.dart`:

```dart
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/domain/models/guest.dart';
import 'package:hadir/presentation/widgets/instansi_detail_sheet.dart';

GuestModel guest(int id, String nama, {String? noMeja, bool? hadir}) =>
    GuestModel(
      id: id,
      qrPayload: '{}',
      nama: nama,
      instansi: 'PT ABC',
      noMeja: noMeja,
      kehadiran: hadir,
      scannedAt: DateTime(2024),
      createdAt: DateTime(2024),
    );

void main() {
  testWidgets('menampilkan tamu Hadir dan Tidak Hadir', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          instansiGuestsProvider.overrideWith((ref, instansi) async => [
                guest(1, 'Zara', noMeja: '5', hadir: true),
                guest(2, 'Budi', noMeja: null, hadir: false),
                guest(3, 'Ani', hadir: null),
              ]),
        ],
        child: const MaterialApp(
          home: Scaffold(body: InstansiDetailSheet(instansi: 'PT ABC')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hadir (1)'), findsOneWidget);
    expect(find.text('Tidak Hadir (2)'), findsOneWidget);
    expect(find.text('Zara'), findsOneWidget);
    expect(find.text('Budi'), findsOneWidget);
    expect(find.text('Ani'), findsOneWidget);
    expect(find.text('Meja 5'), findsOneWidget);
  });

  testWidgets('menampilkan pesan kosong bila tidak ada tamu', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          instansiGuestsProvider.overrideWith((ref, instansi) async => []),
        ],
        child: const MaterialApp(
          home: Scaffold(body: InstansiDetailSheet(instansi: 'CV Kosong')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Belum ada yang hadir'), findsOneWidget);
    expect(find.text('Semua sudah hadir'), findsOneWidget);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/instansi_detail_sheet_test.dart`
Expected: FAIL — file/widget belum ada.

- [ ] **Step 3: Implement `InstansiDetailSheet`**

Di `lib/presentation/widgets/instansi_detail_sheet.dart`, buat `ConsumerWidget` yang `ref.watch(instansiGuestsProvider(instansi))`. Saat data: pisahkan `hadir = g.kehadiran == true` dan `tidak = g.kehadiran != true` (null dianggap tidak hadir). Tampilkan judul instansi, header `'Hadir (${hadir.length})'` dan `'Tidak Hadir (${tidak.length})'`, daftar nama (dan `'Meja ${noMeja}'` bila noMeja tidak kosong), dengan pesan kosong `'Belum ada yang hadir'` / `'Semua sudah hadir'`. Bungkus konten dalam `SingleChildScrollView`/`ListView` agar bisa di-scroll. Sertakan state loading (`CircularProgressIndicator`) dan error (teks error).

- [ ] **Step 4: Run widget test to verify it passes**

Run: `flutter test test/instansi_detail_sheet_test.dart`
Expected: PASS.

- [ ] **Step 5: Wire tap baris di `stats_screen.dart`**

Bungkus isi baris instansi (di `_buildInstansiBreakdown`) dengan `InkWell` yang memanggil:

```dart
showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => InstansiDetailSheet(instansi: entry.key),
);
```

Import `instansi_detail_sheet.dart`. Pastikan `InkWell` punya `borderRadius` bila perlu agar rapi.

- [ ] **Step 6: Run analyze + full tests**

Run: `flutter analyze` → No issues found.
Run: `flutter test --dart-define=QR_ENCRYPTION_KEY=test-key-32-bytes-abcdefghijklmn` → All tests passed.

- [ ] **Step 7: Commit**

```bash
git add lib/presentation/widgets/instansi_detail_sheet.dart lib/presentation/screens/stats_screen.dart test/instansi_detail_sheet_test.dart
git commit -m "feat: bottom sheet detail tamu per instansi"
```
