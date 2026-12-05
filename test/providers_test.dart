import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hadir/core/models/filter_params.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/data/database/app_database.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';

void main() {
  group('Providers', () {
    late ProviderContainer container;
    late AppDatabase database;

    setUp(() async {
      database = AppDatabase.forTesting(NativeDatabase.memory());
      container = ProviderContainer(
        overrides: [databaseProvider.overrideWithValue(database)],
      );
    });

    tearDown(() async {
      await database.close();
      container.dispose();
    });

    test(
      'filteredGuestListProvider returns first page with default filter',
      () async {
        // Insert test data
        final now = DateTime.now();
        final epochMs = now.millisecondsSinceEpoch;

        await database
            .into(database.guests)
            .insert(
              GuestsCompanion(
                qrPayload: const Value('{"id":"TAMU-001","nama":"Budi"}'),
                nama: const Value('Budi'),
                instansi: const Value('PT ABC'),
                noMeja: const Value('5'),
                scannedAt: Value(epochMs),
                createdAt: Value(epochMs),
              ),
            );

        await database
            .into(database.guests)
            .insert(
              GuestsCompanion(
                qrPayload: const Value('{"id":"TAMU-002","nama":"Siti"}'),
                nama: const Value('Siti'),
                instansi: const Value('CV XYZ'),
                noMeja: const Value('10'),
                scannedAt: Value(epochMs - 1000),
                createdAt: Value(epochMs - 1000),
              ),
            );

        final result = await container.read(
          filteredGuestListProvider(const FilterParams()).future,
        );

        expect(result.length, 2);
        expect(result[0].nama, 'Budi'); // Latest first (desc scannedAt)
        expect(result[1].nama, 'Siti');
      },
    );

    test(
      'filteredGuestListProvider updates when filterParams changes',
      () async {
        // Insert test data with kehadiran column
        final now = DateTime.now();
        final epochMs = now.millisecondsSinceEpoch;
        final laterMs = epochMs + 1000; // scannedAt > createdAt for attended

        await database
            .into(database.guests)
            .insert(
              GuestsCompanion(
                qrPayload: const Value(
                  '{"id":"TAMU-001","nama":"Budi","kehadiran":true}',
                ),
                nama: const Value('Budi'),
                instansi: const Value('PT ABC'),
                noMeja: const Value('5'),
                scannedAt: Value(laterMs), // scannedAt > createdAt = attended
                createdAt: Value(epochMs),
                kehadiran: const Value(true),
              ),
            );

        await database
            .into(database.guests)
            .insert(
              GuestsCompanion(
                qrPayload: const Value(
                  '{"id":"TAMU-002","nama":"Siti","kehadiran":false}',
                ),
                nama: const Value('Siti'),
                instansi: const Value('CV XYZ'),
                noMeja: const Value('10'),
                scannedAt: Value(epochMs - 1000),
                createdAt: Value(
                  epochMs - 1000,
                ), // scannedAt == createdAt = not attended
                kehadiran: const Value(false),
              ),
            );

        // Default filter (no kehadiranFilter) - should return both
        final allResult = await container.read(
          filteredGuestListProvider(const FilterParams()).future,
        );
        expect(allResult.length, 2);

        // Filter with kehadiranFilter = true - should return only Budi (kehadiran=true)
        final attendedResult = await container.read(
          filteredGuestListProvider(const FilterParams(kehadiranFilter: true))
              .future,
        );
        expect(attendedResult.length, 1);
        expect(attendedResult[0].nama, 'Budi');

        // Filter with kehadiranFilter = false - should return only Siti (kehadiran=false)
        final notAttendedResult = await container.read(
          filteredGuestListProvider(const FilterParams(kehadiranFilter: false))
              .future,
        );
        expect(notAttendedResult.length, 1);
        expect(notAttendedResult[0].nama, 'Siti');
      },
    );

    test('guestListProvider still works (backward compat)', () async {
      final now = DateTime.now();
      final epochMs = now.millisecondsSinceEpoch;

      await database
          .into(database.guests)
          .insert(
            GuestsCompanion(
              qrPayload: const Value('{"id":"TAMU-001","nama":"Budi"}'),
              nama: const Value('Budi'),
              instansi: const Value('PT ABC'),
              noMeja: const Value('5'),
              scannedAt: Value(epochMs),
              createdAt: Value(epochMs),
            ),
          );

      final result = await container.read(guestListProvider.future);

      expect(result.length, 1);
      expect(result[0].nama, 'Budi');
    });
  });
}
