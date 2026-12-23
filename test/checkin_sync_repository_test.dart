import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:hadir/data/database/app_database.dart';
import 'package:hadir/data/repositories/guest_repository.dart';
import 'package:hadir/domain/models/guest.dart';
import 'package:hadir/domain/models/qr_payload.dart';

void main() {
  late AppDatabase database;
  late GuestRepository repository;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = GuestRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  Future<int> seedGuest({
    required String qrPayload,
    String nama = 'Tamu',
    String? instansi,
    String? noMeja,
    bool? kehadiran,
    int? checkinAt,
    required int scannedAt,
    int? createdAt,
    String? idUnik,
    String customFields = '{}',
  }) {
    return database
        .into(database.guests)
        .insert(
          GuestsCompanion(
            qrPayload: Value(qrPayload),
            nama: Value(nama),
            instansi: Value(instansi),
            noMeja: Value(noMeja),
            kehadiran: Value(kehadiran),
            checkinAt: Value(checkinAt),
            scannedAt: Value(scannedAt),
            createdAt: Value(createdAt ?? scannedAt),
            idUnik: Value(idUnik),
            customFields: Value(customFields),
          ),
        );
  }

  group('checkInByPayload', () {
    test(
      'menandai hadir dan mengisi checkinAt tanpa mengubah scannedAt',
      () async {
        final payload = QrPayload(
          id: 'C1',
          nama: 'Tamu Cepat',
          kehadiran: false,
        );
        await repository.upsertFromQr(payload);
        final fixedScanned = DateTime(2024, 1, 15, 10).millisecondsSinceEpoch;
        await (database.update(database.guests)..where((t) => t.id.equals(1)))
            .write(GuestsCompanion(scannedAt: Value(fixedScanned)));

        final result = await repository.checkInByPayload(payload);

        expect(result, isA<CheckInSuccess>());
        final guest = (result as CheckInSuccess).guest;
        expect(guest.kehadiran, isTrue);
        expect(guest.checkinAt, isNotNull);
        expect(guest.scannedAt.millisecondsSinceEpoch, fixedScanned);

        final rows = await repository.getAllGuestRows();
        expect(rows.single.checkinAt, isNotNull);
        expect(rows.single.kehadiran, isTrue);
        expect(rows.single.scannedAt, fixedScanned);
      },
    );

    test(
      'sudah hadir mengembalikan CheckInAlready tanpa menimpa checkinAt',
      () async {
        final payload = QrPayload(id: 'C2', nama: 'Sudah Hadir');
        await seedGuest(
          qrPayload: payload.toJson(),
          nama: payload.nama!,
          kehadiran: true,
          checkinAt: 1000,
          scannedAt: 500,
        );

        final result = await repository.checkInByPayload(payload);

        expect(result, isA<CheckInAlready>());
        final guest = (result as CheckInAlready).guest;
        expect(guest.checkinAt!.millisecondsSinceEpoch, 1000);
        final rows = await repository.getAllGuestRows();
        expect(rows.single.checkinAt, 1000);
      },
    );

    test(
      'tidak ditemukan mengembalikan CheckInNotFound tanpa insert',
      () async {
        final payload = QrPayload(id: 'NOPE', nama: 'Tidak Ada');

        final result = await repository.checkInByPayload(payload);

        expect(result, isA<CheckInNotFound>());
        expect((result as CheckInNotFound).payload, payload);
        expect(await repository.count(), 0);
      },
    );

    test('mencocokkan lewat idUnik lalu fallback qrPayload', () async {
      await seedGuest(
        qrPayload: '{"id":"LOKAL-1","nama":"Lokal"}',
        nama: 'Lokal',
        kehadiran: false,
        scannedAt: 100,
        idUnik: 'U-1',
      );
      final byIdUnik = await repository.checkInByPayload(
        QrPayload(id: 'QR-1', idUnik: 'U-1', nama: 'QR', kehadiran: true),
      );
      expect(byIdUnik, isA<CheckInSuccess>());
      expect(await repository.count(), 1);

      final fallbackPayload = QrPayload(
        id: 'FALLBACK-1',
        nama: 'Fallback',
        kehadiran: false,
      );
      await repository.upsertFromQr(fallbackPayload);
      final byQrPayload = await repository.checkInByPayload(fallbackPayload);
      expect(byQrPayload, isA<CheckInSuccess>());
      expect(await repository.count(), 2);
    });
  });

  group('mergeGuests', () {
    test('menambah tamu baru dengan waktu asli dipertahankan', () async {
      final incoming = GuestModel(
        id: 999,
        qrPayload: '{"id":"M1","nama":"Baru"}',
        nama: 'Baru',
        instansi: 'PT A',
        noMeja: '2',
        kehadiran: true,
        idUnik: 'M1',
        checkinAt: DateTime.fromMillisecondsSinceEpoch(2000),
        scannedAt: DateTime.fromMillisecondsSinceEpoch(1000),
        createdAt: DateTime.fromMillisecondsSinceEpoch(500),
        customFields: {'a': 'b'},
      );

      final result = await repository.mergeGuests([incoming]);

      expect(result.added, 1);
      expect(result.updated, 0);
      expect(result.unchanged, 0);
      final rows = await repository.getAll();
      expect(rows.length, 1);
      final g = rows.single;
      expect(g.nama, 'Baru');
      expect(g.instansi, 'PT A');
      expect(g.noMeja, '2');
      expect(g.kehadiran, isTrue);
      expect(g.idUnik, 'M1');
      expect(g.scannedAt.millisecondsSinceEpoch, 1000);
      expect(g.createdAt.millisecondsSinceEpoch, 500);
      expect(g.checkinAt!.millisecondsSinceEpoch, 2000);
      expect(g.customFields, {'a': 'b'});
    });

    test('mengisi field kosong dan tidak menimpa field terisi', () async {
      const qr1 = '{"id":"P1"}';
      const qr2 = '{"id":"P2"}';
      await seedGuest(
        qrPayload: qr1,
        nama: '',
        instansi: 'PT Lama',
        noMeja: '',
        kehadiran: false,
        scannedAt: 100,
        customFields: '{}',
      );
      await seedGuest(
        qrPayload: qr2,
        nama: 'Siti',
        instansi: 'PT Terisi',
        noMeja: '3',
        kehadiran: false,
        scannedAt: 100,
        customFields: '{"k":"v"}',
      );

      final result = await repository.mergeGuests([
        GuestModel(
          id: 901,
          qrPayload: qr1,
          nama: 'Budi',
          instansi: 'PT Baru',
          noMeja: '5',
          kehadiran: false,
          scannedAt: DateTime.fromMillisecondsSinceEpoch(900),
          createdAt: DateTime.fromMillisecondsSinceEpoch(900),
          customFields: {'x': 'y'},
        ),
        GuestModel(
          id: 902,
          qrPayload: qr2,
          nama: 'Nama Lain',
          instansi: 'PT Lain',
          noMeja: '9',
          kehadiran: false,
          scannedAt: DateTime.fromMillisecondsSinceEpoch(900),
          createdAt: DateTime.fromMillisecondsSinceEpoch(900),
          customFields: {'z': 'w'},
        ),
      ]);

      expect(result.added, 0);
      expect(result.updated, 1);
      expect(result.unchanged, 1);
      final rows = await repository.getAll();
      final byQr = {for (final g in rows) g.qrPayload: g};
      expect(byQr[qr1]!.nama, 'Budi');
      expect(byQr[qr1]!.instansi, 'PT Lama');
      expect(byQr[qr1]!.noMeja, '5');
      expect(byQr[qr1]!.customFields, {'x': 'y'});
      expect(byQr[qr2]!.nama, 'Siti');
      expect(byQr[qr2]!.instansi, 'PT Terisi');
      expect(byQr[qr2]!.noMeja, '3');
      expect(byQr[qr2]!.customFields, {'k': 'v'});
    });

    test(
      'kehadiran true menang dan checkinAt paling awal dipertahankan',
      () async {
        const qrA = '{"id":"A"}';
        const qrB = '{"id":"B"}';
        const qrC = '{"id":"C"}';
        await seedGuest(
          qrPayload: qrA,
          nama: 'A',
          kehadiran: false,
          checkinAt: null,
          scannedAt: 100,
        );
        await seedGuest(
          qrPayload: qrB,
          nama: 'B',
          kehadiran: true,
          checkinAt: 1000,
          scannedAt: 100,
        );
        await seedGuest(
          qrPayload: qrC,
          nama: 'C',
          kehadiran: true,
          checkinAt: 3000,
          scannedAt: 100,
        );

        final result = await repository.mergeGuests([
          GuestModel(
            id: 1,
            qrPayload: qrA,
            nama: 'A',
            kehadiran: true,
            checkinAt: DateTime.fromMillisecondsSinceEpoch(2000),
            scannedAt: DateTime.fromMillisecondsSinceEpoch(100),
            createdAt: DateTime.fromMillisecondsSinceEpoch(100),
          ),
          GuestModel(
            id: 2,
            qrPayload: qrB,
            nama: 'B',
            kehadiran: true,
            checkinAt: DateTime.fromMillisecondsSinceEpoch(2000),
            scannedAt: DateTime.fromMillisecondsSinceEpoch(100),
            createdAt: DateTime.fromMillisecondsSinceEpoch(100),
          ),
          GuestModel(
            id: 3,
            qrPayload: qrC,
            nama: 'C',
            kehadiran: true,
            checkinAt: DateTime.fromMillisecondsSinceEpoch(2000),
            scannedAt: DateTime.fromMillisecondsSinceEpoch(100),
            createdAt: DateTime.fromMillisecondsSinceEpoch(100),
          ),
        ]);

        expect(result.added, 0);
        expect(result.updated, 2);
        expect(result.unchanged, 1);
        final rows = await repository.getAll();
        final byQr = {for (final g in rows) g.qrPayload: g};
        expect(byQr[qrA]!.kehadiran, isTrue);
        expect(byQr[qrA]!.checkinAt!.millisecondsSinceEpoch, 2000);
        expect(byQr[qrB]!.checkinAt!.millisecondsSinceEpoch, 1000);
        expect(byQr[qrC]!.checkinAt!.millisecondsSinceEpoch, 2000);
      },
    );

    test(
      'idempoten: merge dua kali tidak mengubah apa pun di run kedua',
      () async {
        const qrLocal = '{"id":"L1"}';
        const qrNew = '{"id":"N1"}';
        await seedGuest(
          qrPayload: qrLocal,
          nama: '',
          instansi: null,
          kehadiran: false,
          scannedAt: 100,
          idUnik: 'U-L1',
        );
        final incoming = [
          GuestModel(
            id: 10,
            qrPayload: qrLocal,
            nama: 'Diisi',
            instansi: 'PT Sync',
            kehadiran: true,
            idUnik: 'U-L1',
            checkinAt: DateTime.fromMillisecondsSinceEpoch(2000),
            scannedAt: DateTime.fromMillisecondsSinceEpoch(100),
            createdAt: DateTime.fromMillisecondsSinceEpoch(100),
          ),
          GuestModel(
            id: 11,
            qrPayload: qrNew,
            nama: 'Baru',
            instansi: 'PT Baru',
            kehadiran: true,
            idUnik: 'U-N1',
            checkinAt: DateTime.fromMillisecondsSinceEpoch(3000),
            scannedAt: DateTime.fromMillisecondsSinceEpoch(3000),
            createdAt: DateTime.fromMillisecondsSinceEpoch(3000),
          ),
        ];

        final first = await repository.mergeGuests(incoming);
        expect(first.added, 1);
        expect(first.updated, 1);
        expect(first.unchanged, 0);

        final second = await repository.mergeGuests(incoming);
        expect(second.added, 0);
        expect(second.updated, 0);
        expect(second.unchanged, 2);
        expect(await repository.count(), 2);
      },
    );

    test('cocok via idUnik meski qrPayload berbeda', () async {
      await seedGuest(
        qrPayload: '{"id":"A"}',
        nama: '',
        kehadiran: false,
        scannedAt: 100,
        idUnik: 'U1',
      );

      final result = await repository.mergeGuests([
        GuestModel(
          id: 77,
          qrPayload: '{"id":"B"}',
          nama: 'Nama Baru',
          kehadiran: false,
          idUnik: 'U1',
          scannedAt: DateTime.fromMillisecondsSinceEpoch(500),
          createdAt: DateTime.fromMillisecondsSinceEpoch(500),
        ),
      ]);

      expect(result.added, 0);
      expect(result.updated, 1);
      expect(await repository.count(), 1);
      final rows = await repository.getAll();
      expect(rows.single.idUnik, 'U1');
      expect(rows.single.qrPayload, '{"id":"A"}');
      expect(rows.single.nama, 'Nama Baru');
    });

    test('tidak menghapus tamu yang tidak ada di incoming', () async {
      await seedGuest(qrPayload: '{"id":"K1"}', nama: 'K1', scannedAt: 100);
      await seedGuest(qrPayload: '{"id":"K2"}', nama: 'K2', scannedAt: 100);

      final result = await repository.mergeGuests([
        GuestModel(
          id: 1,
          qrPayload: '{"id":"K1"}',
          nama: 'K1',
          scannedAt: DateTime.fromMillisecondsSinceEpoch(100),
          createdAt: DateTime.fromMillisecondsSinceEpoch(100),
        ),
      ]);

      expect(result.added, 0);
      expect(result.updated, 0);
      expect(result.unchanged, 1);
      expect(await repository.count(), 2);
    });

    test('menormalkan idUnik kosong/whitespace menjadi null', () async {
      const localQr = '{"id":"BLANK"}';
      await seedGuest(
        qrPayload: localQr,
        nama: '',
        scannedAt: 100,
        idUnik: '   ',
      );

      final inserted = await repository.mergeGuests([
        GuestModel(
          id: 1,
          qrPayload: '{"id":"BARU"}',
          nama: 'Baru',
          idUnik: ' \t ',
          scannedAt: DateTime.fromMillisecondsSinceEpoch(200),
          createdAt: DateTime.fromMillisecondsSinceEpoch(200),
        ),
        GuestModel(
          id: 2,
          qrPayload: localQr,
          nama: 'Diisi',
          scannedAt: DateTime.fromMillisecondsSinceEpoch(100),
          createdAt: DateTime.fromMillisecondsSinceEpoch(100),
        ),
      ]);

      expect(inserted.added, 1);
      expect(inserted.updated, 1);
      final rows = await repository.getAll();
      expect(rows.length, 2);
      expect(rows.every((g) => g.idUnik == null), isTrue);
    });

    test(
      'batch: baris baru/update langsung dikenali incoming berikutnya',
      () async {
        const localQr = '{"id":"A"}';
        await seedGuest(qrPayload: localQr, nama: '', scannedAt: 100);

        DateTime at(int ms) => DateTime.fromMillisecondsSinceEpoch(ms);
        final result = await repository.mergeGuests([
          GuestModel(
            id: 1,
            qrPayload: localQr,
            nama: 'Pertama',
            idUnik: 'U-BATCH',
            scannedAt: at(100),
            createdAt: at(100),
          ),
          GuestModel(
            id: 2,
            qrPayload: '{"id":"B"}',
            nama: 'Kedua',
            idUnik: 'U-BATCH',
            scannedAt: at(200),
            createdAt: at(200),
          ),
          GuestModel(
            id: 3,
            qrPayload: '{"id":"C"}',
            nama: 'Baru',
            idUnik: 'U-NEW',
            scannedAt: at(300),
            createdAt: at(300),
          ),
          GuestModel(
            id: 4,
            qrPayload: '{"id":"C"}',
            nama: 'Baru Lagi',
            idUnik: 'U-NEW',
            scannedAt: at(400),
            createdAt: at(400),
          ),
        ]);

        expect(result.added, 1);
        expect(result.updated, 1);
        expect(result.unchanged, 2);
        expect(await repository.count(), 2);
      },
    );

    test('MergeResult mendukung equality dan toString', () {
      const a = MergeResult(added: 1, updated: 2, unchanged: 3);
      const b = MergeResult(added: 1, updated: 2, unchanged: 3);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.toString(), contains('added: 1'));
    });
  });

  group('upsertFromQr checkinAt', () {
    test('insert hadir true mengisi checkinAt; simpan ulang hadir tidak menimpa checkinAt', () async {
      final payload = QrPayload(
        id: 'UP1',
        nama: 'Tamu Upsert',
        kehadiran: true,
      );

      final first = await repository.upsertFromQr(payload);
      expect(first.isDuplicate, isFalse);
      expect(first.guest.checkinAt, isNotNull);
      expect(
        (await repository.getAllGuestRows()).single.checkinAt,
        first.guest.checkinAt!.millisecondsSinceEpoch,
      );

      await (database.update(database.guests)
            ..where((t) => t.id.equals(first.guest.id)))
          .write(const GuestsCompanion(checkinAt: Value(1000)));

      final second = await repository.upsertFromQr(payload);
      expect(second.isDuplicate, isTrue);
      expect(second.guest.checkinAt!.millisecondsSinceEpoch, 1000);
      expect((await repository.getAllGuestRows()).single.checkinAt, 1000);
    });

    test('update kehadiran false->true mengisi checkinAt', () async {
      final payload = QrPayload(
        id: 'UP2',
        idUnik: 'U-UP2',
        nama: 'Tamu Upsert 2',
        kehadiran: false,
      );
      final first = await repository.upsertFromQr(payload);
      expect(first.guest.checkinAt, isNull);

      final updated = await repository.upsertFromQr(
        QrPayload(
          id: 'UP2',
          idUnik: 'U-UP2',
          nama: 'Tamu Upsert 2',
          kehadiran: true,
        ),
      );
      expect(updated.isDuplicate, isTrue);
      expect(updated.guest.kehadiran, isTrue);
      expect(updated.guest.checkinAt, isNotNull);
      expect(
        (await repository.getAllGuestRows()).single.checkinAt,
        updated.guest.checkinAt!.millisecondsSinceEpoch,
      );
    });
  });

  group('statistik waktu', () {
    test(
      'todayCount memakai checkinAt hari ini walau scannedAt minggu lalu',
      () async {
        final now = DateTime.now();
        final weekAgo = now.subtract(const Duration(days: 7));
        await seedGuest(
          qrPayload: '{"id":"S1"}',
          nama: 'S1',
          kehadiran: true,
          scannedAt: weekAgo.millisecondsSinceEpoch,
          checkinAt: now.millisecondsSinceEpoch,
        );

        final stats = await repository.getStats();

        expect(stats.total, 1);
        expect(stats.todayCount, 1);
        expect(stats.thisWeekCount, 1);
      },
    );

    test('data lama checkinAt null memakai scannedAt', () async {
      final now = DateTime.now();
      final weekAgo = now.subtract(const Duration(days: 7));
      await seedGuest(
        qrPayload: '{"id":"S2"}',
        nama: 'S2',
        scannedAt: now.millisecondsSinceEpoch,
      );
      await seedGuest(
        qrPayload: '{"id":"S3"}',
        nama: 'S3',
        scannedAt: weekAgo.millisecondsSinceEpoch,
      );

      final stats = await repository.getStats();

      expect(stats.total, 2);
      expect(stats.todayCount, 1);
      expect(stats.thisWeekCount, 1);
    });

    test(
      'getHourlyScanCounts dan getPeakHour memakai checkinAt ?? scannedAt',
      () async {
        final now = DateTime.now();
        final scanTime = DateTime(
          now.year,
          now.month,
          now.day,
          9,
        ).millisecondsSinceEpoch;
        final checkinTime = DateTime(
          now.year,
          now.month,
          now.day,
          14,
        ).millisecondsSinceEpoch;
        await seedGuest(
          qrPayload: '{"id":"H1"}',
          nama: 'H1',
          scannedAt: scanTime,
          checkinAt: checkinTime,
        );

        final counts = await repository.getHourlyScanCounts();
        final peak = await repository.getPeakHour();

        expect(counts, {14: 1});
        expect(counts.containsKey(9), isFalse);
        expect(peak, 14);
      },
    );
  });
}
