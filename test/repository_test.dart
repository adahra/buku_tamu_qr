import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:hadir/core/models/filter_params.dart';
import 'package:hadir/data/database/app_database.dart';
import 'package:hadir/data/repositories/guest_repository.dart';

import 'dart:convert';

import 'package:hadir/domain/models/qr_payload.dart';
import 'package:hadir/core/utils/backup_service.dart';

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

  Future<void> seedTestData() async {
    // Use a fixed base time for deterministic tests
    final baseTime = DateTime(2024, 1, 15, 12, 0, 0);

    // Guest 1: Hadir, punya no meja, instansi PT ABC (scanned today at 10:00)
    await repository.upsertFromQr(
      QrPayload(
        id: 'TAMU-001',
        nama: 'Budi Santoso',
        instansi: 'PT ABC',
        noMeja: '5',
        kehadiran: true,
      ),
    );
    await (database.update(
      database.guests,
    )..where((t) => t.id.equals(1))).write(
      GuestsCompanion(
        scannedAt: Value(baseTime.copyWith(hour: 10).millisecondsSinceEpoch),
        createdAt: Value(baseTime.millisecondsSinceEpoch),
      ),
    );

    // Guest 2: Belum hadir, punya no meja, instansi PT ABC
    await repository.upsertFromQr(
      QrPayload(
        id: 'TAMU-002',
        nama: 'Siti Rahayu',
        instansi: 'PT ABC',
        noMeja: '3',
        kehadiran: false,
      ),
    );

    // Guest 3: Hadir, tidak punya no meja, instansi CV XYZ (scanned 1 day ago at 14:00)
    await repository.upsertFromQr(
      QrPayload(
        id: 'TAMU-003',
        nama: 'Ahmad Fauzi',
        instansi: 'CV XYZ',
        noMeja: null,
        kehadiran: true,
      ),
    );
    await (database.update(
      database.guests,
    )..where((t) => t.id.equals(3))).write(
      GuestsCompanion(
        scannedAt: Value(
          baseTime
              .subtract(const Duration(days: 1))
              .copyWith(hour: 14)
              .millisecondsSinceEpoch,
        ),
        createdAt: Value(
          baseTime.subtract(const Duration(days: 1)).millisecondsSinceEpoch,
        ),
      ),
    );

    // Guest 4: Belum hadir, tidak punya no meja, instansi PT DEF
    await repository.upsertFromQr(
      QrPayload(
        id: 'TAMU-004',
        nama: 'Dewi Lestari',
        instansi: 'PT DEF',
        noMeja: '',
        kehadiran: false,
      ),
    );

    // Guest 5: Hadir, punya no meja, instansi PT ABC (scanned 2 days ago at 09:00, created 7 days ago)
    await repository.upsertFromQr(
      QrPayload(
        id: 'TAMU-005',
        nama: 'Eko Prasetyo',
        instansi: 'PT ABC',
        noMeja: '10',
        kehadiran: true,
      ),
    );
    await (database.update(
      database.guests,
    )..where((t) => t.id.equals(5))).write(
      GuestsCompanion(
        scannedAt: Value(
          baseTime
              .subtract(const Duration(days: 2))
              .copyWith(hour: 9)
              .millisecondsSinceEpoch,
        ),
        createdAt: Value(
          baseTime.subtract(const Duration(days: 7)).millisecondsSinceEpoch,
        ),
      ),
    );
  }

  group('GuestRepository - getFiltered', () {
    test('returns all guests when no filters applied', () async {
      await seedTestData();

      final result = await repository.getFiltered(const FilterParams());

      expect(result.length, 5);
    });

    test('searchQuery matches nama case-insensitive', () async {
      await seedTestData();

      final result = await repository.getFiltered(
        const FilterParams(searchQuery: 'budi'),
      );

      expect(result.length, 1);
      expect(result.first.nama, 'Budi Santoso');
    });

    test('searchQuery matches instansi case-insensitive', () async {
      await seedTestData();

      final result = await repository.getFiltered(
        const FilterParams(searchQuery: 'xyz'),
      );

      expect(result.length, 1);
      expect(result.first.instansi, 'CV XYZ');
    });

    test('searchQuery matches partial nama', () async {
      await seedTestData();

      final result = await repository.getFiltered(
        const FilterParams(searchQuery: 'siti'),
      );

      expect(result.length, 1);
      expect(result.first.nama, 'Siti Rahayu');
    });

    test('searchQuery matches multiple guests', () async {
      await seedTestData();

      final result = await repository.getFiltered(
        const FilterParams(searchQuery: 'pt abc'),
      );

      expect(result.length, 3);
      expect(result.every((g) => g.instansi == 'PT ABC'), isTrue);
    });

    test('searchQuery empty returns all guests', () async {
      await seedTestData();

      final result = await repository.getFiltered(
        const FilterParams(searchQuery: ''),
      );

      expect(result.length, 5);
    });

    test('kehadiranFilter true returns only attended guests', () async {
      await seedTestData();

      final result = await repository.getFiltered(
        const FilterParams(kehadiranFilter: true),
      );

      expect(result.length, 3);
      expect(result.every((g) => g.kehadiran == true), isTrue);
    });

    test('kehadiranFilter false returns only not attended guests', () async {
      await seedTestData();

      final result = await repository.getFiltered(
        const FilterParams(kehadiranFilter: false),
      );

      expect(result.length, 2);
      expect(result.every((g) => g.kehadiran == false), isTrue);
    });

    test('dateRangeStart filters guests from start date', () async {
      await seedTestData();

      final baseTime = DateTime(2024, 1, 15, 12, 0, 0);
      final startDate = baseTime.subtract(const Duration(days: 3));
      final result = await repository.getFiltered(
        FilterParams(dateRangeStart: startDate),
      );

      expect(result.length, 5);
    });

    test('dateRangeEnd filters guests until end date', () async {
      await seedTestData();

      final baseTime = DateTime(2024, 1, 15, 12, 0, 0);
      final endDate = baseTime.subtract(const Duration(days: 1));
      final result = await repository.getFiltered(
        FilterParams(dateRangeEnd: endDate),
      );

      expect(result.length, 1);
      expect(
        result.every(
          (g) =>
              g.scannedAt.isBefore(endDate) ||
              g.scannedAt.isAtSameMomentAs(endDate),
        ),
        isTrue,
      );
    });

    test('dateRangeStart and dateRangeEnd together filter range', () async {
      await seedTestData();

      final baseTime = DateTime(2024, 1, 15, 12, 0, 0);
      final startDate = baseTime.subtract(const Duration(days: 3));
      final endDate = baseTime.subtract(const Duration(hours: 1));
      final result = await repository.getFiltered(
        FilterParams(dateRangeStart: startDate, dateRangeEnd: endDate),
      );

      expect(result.length, 3);
    });

    test('noMejaFilter true returns guests with table number', () async {
      await seedTestData();

      final result = await repository.getFiltered(
        const FilterParams(noMejaFilter: true),
      );

      expect(result.length, 3);
      expect(
        result.every((g) => g.noMeja != null && g.noMeja!.isNotEmpty),
        isTrue,
      );
    });

    test('noMejaFilter false returns guests without table number', () async {
      await seedTestData();

      final result = await repository.getFiltered(
        const FilterParams(noMejaFilter: false),
      );

      expect(result.length, 2);
      expect(
        result.every((g) => g.noMeja == null || g.noMeja!.isEmpty),
        isTrue,
      );
    });

    test('instansiFilter returns guests matching instansi', () async {
      await seedTestData();

      final result = await repository.getFiltered(
        const FilterParams(instansiFilter: 'PT ABC'),
      );

      expect(result.length, 3);
      expect(result.every((g) => g.instansi == 'PT ABC'), isTrue);
    });

    test('instansiFilter is case-insensitive', () async {
      await seedTestData();

      final result = await repository.getFiltered(
        const FilterParams(instansiFilter: 'pt def'),
      );

      expect(result.length, 1);
      expect(result.single.instansi, 'PT DEF');
    });

    test('getDistinctInstansi returns unique non-empty instansi', () async {
      await seedTestData();

      final result = await repository.getDistinctInstansi();

      expect(result, ['CV XYZ', 'PT ABC', 'PT DEF']);
    });

    test('combined filters work together', () async {
      await seedTestData();

      final result = await repository.getFiltered(
        const FilterParams(
          searchQuery: 'pt abc',
          kehadiranFilter: true,
          noMejaFilter: true,
        ),
      );

      expect(result.length, 2);
      expect(result.every((g) => g.instansi == 'PT ABC'), isTrue);
      expect(result.every((g) => g.kehadiran == true), isTrue);
      expect(
        result.every((g) => g.noMeja != null && g.noMeja!.isNotEmpty),
        isTrue,
      );
    });

    test('pagination limit returns correct number of items', () async {
      await seedTestData();

      final result = await repository.getFiltered(const FilterParams(limit: 2));

      expect(result.length, 2);
    });

    test('pagination offset skips correct number of items', () async {
      await seedTestData();

      final page1 = await repository.getFiltered(
        const FilterParams(limit: 2, offset: 0),
      );
      final page2 = await repository.getFiltered(
        const FilterParams(limit: 2, offset: 2),
      );

      expect(page1.length, 2);
      expect(page2.length, 2);
      expect(page1.first.id, isNot(page2.first.id));
    });

    test('results ordered by scannedAt descending', () async {
      await seedTestData();

      final result = await repository.getFiltered(const FilterParams());

      for (var i = 0; i < result.length - 1; i++) {
        expect(
          result[i].scannedAt.isAfter(result[i + 1].scannedAt) ||
              result[i].scannedAt.isAtSameMomentAs(result[i + 1].scannedAt),
          isTrue,
        );
      }
    });

    test('sortBy nama ascending orders A-Z', () async {
      await seedTestData();

      final result = await repository.getFiltered(
        const FilterParams(sortBy: SortField.nama, sortAsc: true),
      );

      final names = result.map((g) => g.nama).toList();
      final sorted = [...names]..sort();
      expect(names, sorted);
    });

    test('sortBy nama descending orders Z-A', () async {
      await seedTestData();

      final result = await repository.getFiltered(
        const FilterParams(sortBy: SortField.nama, sortAsc: false),
      );

      final names = result.map((g) => g.nama).toList();
      final sorted = [...names]..sort((a, b) => b.compareTo(a));
      expect(names, sorted);
    });

    test('sortBy scannedAt ascending is reverse of default', () async {
      await seedTestData();

      final result = await repository.getFiltered(
        const FilterParams(sortBy: SortField.scannedAt, sortAsc: true),
      );

      for (var i = 0; i < result.length - 1; i++) {
        expect(
          result[i].scannedAt.isBefore(result[i + 1].scannedAt) ||
              result[i].scannedAt.isAtSameMomentAs(result[i + 1].scannedAt),
          isTrue,
        );
      }
    });

    test('sortBy noMeja ascending places empty/null first', () async {
      await seedTestData();

      final result = await repository.getFiltered(
        const FilterParams(sortBy: SortField.noMeja, sortAsc: true),
      );

      expect(
        result.first.noMeja == null || result.first.noMeja!.isEmpty,
        isTrue,
      );
    });

    test('sort applies after filter', () async {
      await seedTestData();

      final result = await repository.getFiltered(
        const FilterParams(
          searchQuery: 'pt abc',
          sortBy: SortField.nama,
          sortAsc: true,
        ),
      );

      expect(result.length, 3);
      final names = result.map((g) => g.nama).toList();
      final sorted = [...names]..sort();
      expect(names, sorted);
    });
  });

  group('GuestRepository - bulk', () {
    test('updateKehadiranForIds affects only given ids', () async {
      await seedTestData();
      final all = await repository.getAll();
      final targetIds = [all[0].id, all[1].id];

      final count = await repository.updateKehadiranForIds(targetIds, true);

      expect(count, 2);
      final after = await repository.getAll();
      for (final g in after) {
        if (targetIds.contains(g.id)) {
          expect(g.kehadiran, isTrue);
        }
      }
    });

    test('updateKehadiranForIds empty list is no-op', () async {
      await seedTestData();
      final count = await repository.updateKehadiranForIds([], true);
      expect(count, 0);
    });

    test('getByIds returns only requested guests', () async {
      await seedTestData();
      final all = await repository.getAll();
      final ids = [all[0].id, all[2].id];

      final result = await repository.getByIds(ids);

      expect(result.length, 2);
      expect(result.map((g) => g.id).toSet(), ids.toSet());
    });

    test('getByIds empty list returns empty', () async {
      expect(await repository.getByIds([]), isEmpty);
    });
  });

  group('GuestRepository - countFiltered', () {
    test('returns correct count when no filters applied', () async {
      await seedTestData();

      final count = await repository.countFiltered(const FilterParams());

      expect(count, 5);
    });

    test('countFiltered matches getFiltered count for searchQuery', () async {
      await seedTestData();

      const params = FilterParams(searchQuery: 'pt abc');
      final list = await repository.getFiltered(params);
      final count = await repository.countFiltered(params);

      expect(count, list.length);
    });

    test(
      'countFiltered matches getFiltered count for kehadiranFilter',
      () async {
        await seedTestData();

        const params = FilterParams(kehadiranFilter: true);
        final list = await repository.getFiltered(params);
        final count = await repository.countFiltered(params);

        expect(count, list.length);
      },
    );

    test('countFiltered matches getFiltered count for dateRange', () async {
      await seedTestData();

      final params = FilterParams(
        dateRangeStart: DateTime.now().subtract(const Duration(days: 3)),
      );
      final list = await repository.getFiltered(params);
      final count = await repository.countFiltered(params);

      expect(count, list.length);
    });

    test(
      'countFiltered matches getFiltered count for instansiFilter',
      () async {
        await seedTestData();

        const params = FilterParams(instansiFilter: 'PT ABC');
        final list = await repository.getFiltered(params);
        final count = await repository.countFiltered(params);

        expect(count, 3);
        expect(count, list.length);
      },
    );

    test('countFiltered matches getFiltered count for noMejaFilter', () async {
      await seedTestData();

      const params = FilterParams(noMejaFilter: true);

      final list = await repository.getFiltered(params);
      final count = await repository.countFiltered(params);

      expect(count, list.length);
    });

    test(
      'countFiltered matches getFiltered count for combined filters',
      () async {
        await seedTestData();

        const params = FilterParams(
          searchQuery: 'budi',
          kehadiranFilter: true,
          noMejaFilter: true,
        );
        final list = await repository.getFiltered(params);
        final count = await repository.countFiltered(params);

        expect(count, list.length);
      },
    );

    test('countFiltered ignores limit and offset', () async {
      await seedTestData();

      const params = FilterParams(limit: 2, offset: 1);
      final count = await repository.countFiltered(params);

      expect(count, 5);
    });
  });

  group('GuestRepository - getStats', () {
    test('returns todayCount, thisWeekCount, uniqueInstansiCount', () async {
      final now = DateTime.now();
      final startOfToday = DateTime(now.year, now.month, now.day);
      final startOfWeek = startOfToday.subtract(
        Duration(days: startOfToday.weekday - DateTime.monday),
      );

      final scannedAts = <int>[
        now.millisecondsSinceEpoch, // today, PT ABC
        startOfWeek.millisecondsSinceEpoch, // week start, CV XYZ
        startOfWeek
            .subtract(const Duration(days: 1))
            .millisecondsSinceEpoch, // last week, PT ABC
        now.millisecondsSinceEpoch, // today, null instansi
      ];
      final instansis = <String?>['PT ABC', 'CV XYZ', 'PT ABC', null];

      for (var i = 0; i < scannedAts.length; i++) {
        await database
            .into(database.guests)
            .insert(
              GuestsCompanion(
                qrPayload: Value('{"id":"T$i"}'),
                nama: Value('Guest $i'),
                instansi: Value(instansis[i]),
                scannedAt: Value(scannedAts[i]),
                createdAt: Value(scannedAts[i]),
                kehadiran: Value(i.isEven),
              ),
            );
      }

      final stats = await repository.getStats();

      final expectedToday = scannedAts
          .where((ms) => ms >= startOfToday.millisecondsSinceEpoch)
          .length;
      final expectedWeek = scannedAts
          .where((ms) => ms >= startOfWeek.millisecondsSinceEpoch)
          .length;
      final expectedInstansi = instansis
          .where((s) => s != null && s.isNotEmpty)
          .toSet()
          .length;

      expect(stats.total, 4);
      expect(stats.todayCount, expectedToday);
      expect(stats.thisWeekCount, expectedWeek);
      expect(stats.uniqueInstansiCount, expectedInstansi);
      expect(stats.uniqueInstansiCount, 2);
    });
  });

  group('GuestRepository - pagination (infinite scroll)', () {
    test('increasing limit returns cumulative rows', () async {
      // Seed 45 guests with distinct scannedAt.
      for (var i = 0; i < 45; i++) {
        await repository.upsertFromQr(QrPayload(id: 'G$i', nama: 'Guest $i'));
      }

      final page1 = await repository.getFiltered(
        const FilterParams(limit: 20, offset: 0),
      );
      final page2 = await repository.getFiltered(
        const FilterParams(limit: 40, offset: 0),
      );
      final page3 = await repository.getFiltered(
        const FilterParams(limit: 60, offset: 0),
      );

      expect(page1.length, 20);
      expect(page2.length, 40);
      expect(page3.length, 45);

      // Cumulative fetch must keep the earlier rows (list stays anchored
      // when appending), i.e. page2 contains page1.
      expect(
        page1
            .map((g) => g.id)
            .toSet()
            .difference(page2.map((g) => g.id).toSet()),
        isEmpty,
      );
    });

    test('countFiltered returns total independent of limit', () async {
      for (var i = 0; i < 45; i++) {
        await repository.upsertFromQr(QrPayload(id: 'C$i', nama: 'Guest $i'));
      }
      expect(await repository.countFiltered(const FilterParams(limit: 20)), 45);
    });
  });

  group('upsertFromQr - idUnik dedup', () {
    test(
      'same idUnik with different id/payload is treated as duplicate',
      () async {
        // Simulate: imported from CSV (idUnik = MEJA1L1)
        final first = await repository.upsertFromQr(
          QrPayload(
            id: 'MEJA13L1',
            idUnik: 'MEJA13L1',
            nama: 'Ninja',
            instansi: 'Computa',
            noMeja: 'MEJA 13',
            kehadiran: false,
          ),
        );
        expect(first.isDuplicate, false);

        // Simulate: scan QR that carries same logical idUnik but different id value
        final second = await repository.upsertFromQr(
          QrPayload(
            id: '363', // QR-generated ID berbeda
            idUnik: 'MEJA13L1', // ID unik sama
            nama: 'Ninja Updated',
            instansi: 'Computa',
            noMeja: 'MEJA 13',
            kehadiran: true,
          ),
        );

        expect(second.isDuplicate, true);
        expect(second.guest.idUnik, 'MEJA13L1');
        expect(second.guest.nama, 'Ninja Updated');
        expect(second.guest.kehadiran, true);

        // Must remain 1 record (no new row)
        final all = await repository.getAll();
        expect(all.length, 1);
        expect(all.first.id, first.guest.id); // same DB row
        expect(all.first.idUnik, 'MEJA13L1');
      },
    );

    test(
      'no idUnik falls back to qrPayload dedup (backward compatible)',
      () async {
        final p = QrPayload(id: 'A1', nama: 'A');
        final first = await repository.upsertFromQr(p);
        final second = await repository.upsertFromQr(p);
        expect(first.isDuplicate, false);
        expect(second.isDuplicate, true);
        expect((await repository.getAll()).length, 1);
      },
    );
  });

  group('backup restore', () {
    test('getAllGuestRows returns rows', () async {
      await repository.upsertFromQr(QrPayload(id: 'A1', nama: 'A'));
      final rows = await repository.getAllGuestRows();
      expect(rows.length, 1);
      expect(rows.first.nama, 'A');
    });

    test('restore replaces guests and settings', () async {
      await repository.upsertFromQr(QrPayload(id: 'OLD', nama: 'Lama'));
      await repository.savePin('999999');
      await repository.setSetting('app_version_seen', 'old');

      final payload = parseBackupJson(
        jsonEncode({
          'format': 'hadir_backup',
          'formatVersion': 1,
          'guests': [
            {
              'qrPayload': '{"id":"NEW1"}',
              'nama': 'Baru1',
              'instansi': null,
              'noMeja': null,
              'kehadiran': true,
              'scannedAt': 1,
              'createdAt': 1,
              'customFields': '{}',
            },
            {
              'qrPayload': '{"id":"NEW2"}',
              'nama': 'Baru2',
              'instansi': 'PT Y',
              'noMeja': null,
              'kehadiran': false,
              'scannedAt': 2,
              'createdAt': 2,
              'customFields': '{}',
            },
          ],
          'appSettings': [
            {'key': 'app_pin', 'value': '111111'},
            {'key': 'app_version_seen', 'value': '1.0.0+1'},
          ],
        }),
      );
      await repository.restoreFromBackup(payload);

      final rows = await repository.getAllGuestRows();
      expect(rows.length, 2);
      expect(rows.map((r) => r.nama).toList()..sort(), ['Baru1', 'Baru2']);
      expect(await repository.getPin(), '111111');
      expect(await repository.getSetting('app_version_seen'), '1.0.0+1');
      expect(await repository.count(), 2);
    });

    test('restoreFromBackup preserves idUnik and checkinAt after backup round-trip', () async {
      await repository.upsertFromQr(
        QrPayload(id: 'UNIK-A', idUnik: 'UNIK-A', nama: 'Asli'),
      );
      await (database.update(
        database.guests,
      )..where((t) => t.idUnik.equals('UNIK-A'))).write(
        GuestsCompanion(
          checkinAt: Value(DateTime(2024, 1, 15, 10).millisecondsSinceEpoch),
        ),
      );

      final backupJson = buildBackupJson(
        appVersion: '1.0.0+1',
        schemaVersion: 6,
        guests: await repository.getAllGuestRows(),
        settings: await repository.getAllSettingRows(),
      );
      await repository.deleteAll();
      expect(await repository.count(), 0);

      await repository.restoreFromBackup(parseBackupJson(backupJson));

      final rows = await repository.getAllGuestRows();
      expect(rows.length, 1);
      expect(rows.single.idUnik, 'UNIK-A');
      expect(
        rows.single.checkinAt,
        DateTime(2024, 1, 15, 10).millisecondsSinceEpoch,
      );
    });

    test('invalid payload does not mutate', () async {
      await repository.upsertFromQr(QrPayload(id: 'KEEP', nama: 'Keep'));
      // simulate validation error at parse layer before any delete
      expect(
        () => parseBackupJson('not json'),
        throwsA(isA<FormatException>()),
      );
      expect(await repository.count(), 1);
    });

    test('setSetting and getSetting round-trip', () async {
      await repository.setSetting('foo', 'bar');
      expect(await repository.getSetting('foo'), 'bar');
      expect(await repository.getSetting('missing'), equals(null));
    });
  });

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

    test('Tanpa Instansi also includes literal Tanpa Instansi rows', () async {
      await seed();
      await repository.upsertFromQr(
        QrPayload(
          id: 'X5',
          nama: 'Bambang',
          instansi: 'Tanpa Instansi',
          kehadiran: false,
        ),
      );
      final result = await repository.getGuestsByInstansi('Tanpa Instansi');
      expect(result.map((g) => g.nama).toList(), ['Ani', 'Bambang']);
    });
  });
}
