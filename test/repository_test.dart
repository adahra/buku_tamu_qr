import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:registrasi_tamu/core/models/filter_params.dart';
import 'package:registrasi_tamu/data/database/app_database.dart';
import 'package:registrasi_tamu/data/repositories/guest_repository.dart';
import 'package:registrasi_tamu/domain/models/qr_payload.dart';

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
    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(days: 1));
    final twoDaysAgo = now.subtract(const Duration(days: 2));
    final lastWeek = now.subtract(const Duration(days: 7));

    // Guest 1: Hadir, punya no meja, instansi PT ABC
    await repository.upsertFromQr(QrPayload(
      id: 'TAMU-001',
      nama: 'Budi Santoso',
      instansi: 'PT ABC',
      noMeja: '5',
    ));
    // Update scannedAt to be different from createdAt (sudah hadir)
    await (database.update(database.guests)
          ..where((t) => t.id.equals(1)))
        .write(GuestsCompanion(scannedAt: Value(now.millisecondsSinceEpoch)));

    // Guest 2: Belum hadir, punya no meja, instansi PT ABC
    await repository.upsertFromQr(QrPayload(
      id: 'TAMU-002',
      nama: 'Siti Rahayu',
      instansi: 'PT ABC',
      noMeja: '3',
    ));

    // Guest 3: Hadir, tidak punya no meja, instansi CV XYZ
    await repository.upsertFromQr(QrPayload(
      id: 'TAMU-003',
      nama: 'Ahmad Fauzi',
      instansi: 'CV XYZ',
      noMeja: null,
    ));
    await (database.update(database.guests)
          ..where((t) => t.id.equals(3)))
        .write(GuestsCompanion(scannedAt: Value(yesterday.millisecondsSinceEpoch)));

    // Guest 4: Belum hadir, tidak punya no meja, instansi PT DEF
    await repository.upsertFromQr(QrPayload(
      id: 'TAMU-004',
      nama: 'Dewi Lestari',
      instansi: 'PT DEF',
      noMeja: '',
    ));

    // Guest 5: Hadir, punya no meja, instansi PT ABC (created last week)
    await repository.upsertFromQr(QrPayload(
      id: 'TAMU-005',
      nama: 'Eko Prasetyo',
      instansi: 'PT ABC',
      noMeja: '10',
    ));
    await (database.update(database.guests)
          ..where((t) => t.id.equals(5)))
        .write(GuestsCompanion(
      scannedAt: Value(twoDaysAgo.millisecondsSinceEpoch),
      createdAt: Value(lastWeek.millisecondsSinceEpoch),
    ));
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
        FilterParams(searchQuery: 'budi'),
      );

      expect(result.length, 1);
      expect(result.first.nama, 'Budi Santoso');
    });

    test('searchQuery matches instansi case-insensitive', () async {
      await seedTestData();

      final result = await repository.getFiltered(
        FilterParams(searchQuery: 'xyz'),
      );

      expect(result.length, 1);
      expect(result.first.instansi, 'CV XYZ');
    });

    test('searchQuery matches partial nama', () async {
      await seedTestData();

      final result = await repository.getFiltered(
        FilterParams(searchQuery: 'santi'),
      );

      expect(result.length, 1);
      expect(result.first.nama, 'Siti Rahayu');
    });

    test('searchQuery matches multiple guests', () async {
      await seedTestData();

      final result = await repository.getFiltered(
        FilterParams(searchQuery: 'pt abc'),
      );

      expect(result.length, 3);
      expect(result.every((g) => g.instansi == 'PT ABC'), isTrue);
    });

    test('searchQuery empty returns all guests', () async {
      await seedTestData();

      final result = await repository.getFiltered(
        FilterParams(searchQuery: ''),
      );

      expect(result.length, 5);
    });

    test('kehadiranFilter true returns only attended guests', () async {
      await seedTestData();

      final result = await repository.getFiltered(
        FilterParams(kehadiranFilter: true),
      );

      expect(result.length, 3);
      expect(result.every((g) => g.scannedAt != g.createdAt), isTrue);
    });

    test('kehadiranFilter false returns only not attended guests', () async {
      await seedTestData();

      final result = await repository.getFiltered(
        FilterParams(kehadiranFilter: false),
      );

      expect(result.length, 2);
      expect(result.every((g) => g.scannedAt == g.createdAt), isTrue);
    });

    test('dateRangeStart filters guests from start date', () async {
      await seedTestData();

      final startDate = DateTime.now().subtract(const Duration(days: 3));
      final result = await repository.getFiltered(
        FilterParams(dateRangeStart: startDate),
      );

      expect(result.length, 5);
    });

    test('dateRangeEnd filters guests until end date', () async {
      await seedTestData();

      final endDate = DateTime.now().subtract(const Duration(days: 1));
      final result = await repository.getFiltered(
        FilterParams(dateRangeEnd: endDate),
      );

      expect(result.length, 2);
      expect(result.every((g) => g.scannedAt.isBefore(endDate) || g.scannedAt.isAtSameMomentAs(endDate)), isTrue);
    });

    test('dateRangeStart and dateRangeEnd together filter range', () async {
      await seedTestData();

      final startDate = DateTime.now().subtract(const Duration(days: 3));
      final endDate = DateTime.now().subtract(const Duration(hours: 1));
      final result = await repository.getFiltered(
        FilterParams(dateRangeStart: startDate, dateRangeEnd: endDate),
      );

      expect(result.length, 2);
    });

    test('noMejaFilter true returns guests with table number', () async {
      await seedTestData();

      final result = await repository.getFiltered(
        FilterParams(noMejaFilter: true),
      );

      expect(result.length, 3);
      expect(result.every((g) => g.noMeja != null && g.noMeja!.isNotEmpty), isTrue);
    });

    test('noMejaFilter false returns guests without table number', () async {
      await seedTestData();

      final result = await repository.getFiltered(
        FilterParams(noMejaFilter: false),
      );

      expect(result.length, 2);
      expect(result.every((g) => g.noMeja == null || g.noMeja!.isEmpty), isTrue);
    });

    test('combined filters work together', () async {
      await seedTestData();

      final result = await repository.getFiltered(
        FilterParams(
          searchQuery: 'pt abc',
          kehadiranFilter: true,
          noMejaFilter: true,
        ),
      );

      expect(result.length, 2);
      expect(result.every((g) => g.instansi == 'PT ABC'), isTrue);
      expect(result.every((g) => g.scannedAt != g.createdAt), isTrue);
      expect(result.every((g) => g.noMeja != null && g.noMeja!.isNotEmpty), isTrue);
    });

    test('pagination limit returns correct number of items', () async {
      await seedTestData();

      final result = await repository.getFiltered(
        FilterParams(limit: 2),
      );

      expect(result.length, 2);
    });

    test('pagination offset skips correct number of items', () async {
      await seedTestData();

      final page1 = await repository.getFiltered(
        FilterParams(limit: 2, offset: 0),
      );
      final page2 = await repository.getFiltered(
        FilterParams(limit: 2, offset: 2),
      );

      expect(page1.length, 2);
      expect(page2.length, 2);
      expect(page1.first.id, isNot(page2.first.id));
    });

    test('results ordered by scannedAt descending', () async {
      await seedTestData();

      final result = await repository.getFiltered(const FilterParams());

      for (var i = 0; i < result.length - 1; i++) {
        expect(result[i].scannedAt.isAfter(result[i + 1].scannedAt) ||
            result[i].scannedAt.isAtSameMomentAs(result[i + 1].scannedAt),
            isTrue);
      }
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

      final params = FilterParams(searchQuery: 'pt abc');
      final list = await repository.getFiltered(params);
      final count = await repository.countFiltered(params);

      expect(count, list.length);
    });

    test('countFiltered matches getFiltered count for kehadiranFilter', () async {
      await seedTestData();

      final params = FilterParams(kehadiranFilter: true);
      final list = await repository.getFiltered(params);
      final count = await repository.countFiltered(params);

      expect(count, list.length);
    });

    test('countFiltered matches getFiltered count for dateRange', () async {
      await seedTestData();

      final params = FilterParams(
        dateRangeStart: DateTime.now().subtract(const Duration(days: 3)),
      );
      final list = await repository.getFiltered(params);
      final count = await repository.countFiltered(params);

      expect(count, list.length);
    });

    test('countFiltered matches getFiltered count for noMejaFilter', () async {
      await seedTestData();

      final params = FilterParams(noMejaFilter: true);
      final list = await repository.getFiltered(params);
      final count = await repository.countFiltered(params);

      expect(count, list.length);
    });

    test('countFiltered matches getFiltered count for combined filters', () async {
      await seedTestData();

      final params = FilterParams(
        searchQuery: 'budi',
        kehadiranFilter: true,
        noMejaFilter: true,
      );
      final list = await repository.getFiltered(params);
      final count = await repository.countFiltered(params);

      expect(count, list.length);
    });

    test('countFiltered ignores limit and offset', () async {
      await seedTestData();

      final params = FilterParams(limit: 2, offset: 1);
      final count = await repository.countFiltered(params);

      expect(count, 5);
    });
  });
}