// Database migration tests

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:hadir/data/database/app_database.dart';

class _TestExecutorUser extends QueryExecutorUser {
  _TestExecutorUser([this.schemaVersion = 1]);

  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {}

  @override
  final int schemaVersion;
}

void main() {
  group('Database Schema v2', () {
    late AppDatabase database;

    setUp(() {
      database = AppDatabase.forTesting(NativeDatabase.memory());
    });

    tearDown(() async {
      await database.close();
    });

    test('customFields column exists with default empty JSON', () async {
      // Insert a guest using v2 schema
      await database
          .into(database.guests)
          .insert(
            GuestsCompanion(
              qrPayload: const Value('{"id":"TAMU-001","nama":"Budi"}'),
              nama: const Value('Budi'),
              instansi: const Value('PT ABC'),
              noMeja: const Value('5'),
              scannedAt: Value(DateTime.now().millisecondsSinceEpoch),
              createdAt: Value(DateTime.now().millisecondsSinceEpoch),
            ),
          );

      final guests = await database.select(database.guests).get();
      expect(guests.length, 1);
      expect(guests.first.customFields, '{}');
    });

    test('customFields can be set explicitly', () async {
      await database
          .into(database.guests)
          .insert(
            GuestsCompanion(
              qrPayload: const Value('{"id":"TAMU-002","nama":"Siti"}'),
              nama: const Value('Siti'),
              instansi: const Value.absent(),
              noMeja: const Value.absent(),
              scannedAt: Value(DateTime.now().millisecondsSinceEpoch),
              createdAt: Value(DateTime.now().millisecondsSinceEpoch),
              customFields: const Value('{"customKey":"customValue"}'),
            ),
          );

      final guests = await database.select(database.guests).get();
      expect(guests.length, 1);
      expect(guests.first.customFields, '{"customKey":"customValue"}');
    });

    test('multiple guests all have customFields default', () async {
      await database
          .into(database.guests)
          .insert(
            GuestsCompanion(
              qrPayload: const Value('{"id":"TAMU-001","nama":"Budi"}'),
              nama: const Value('Budi'),
              instansi: const Value('PT ABC'),
              noMeja: const Value('5'),
              scannedAt: Value(DateTime.now().millisecondsSinceEpoch),
              createdAt: Value(DateTime.now().millisecondsSinceEpoch),
            ),
          );
      await database
          .into(database.guests)
          .insert(
            GuestsCompanion(
              qrPayload: const Value('{"id":"TAMU-002","nama":"Siti"}'),
              nama: const Value('Siti'),
              instansi: const Value.absent(),
              noMeja: const Value.absent(),
              scannedAt: Value(DateTime.now().millisecondsSinceEpoch),
              createdAt: Value(DateTime.now().millisecondsSinceEpoch),
            ),
          );
      await database
          .into(database.guests)
          .insert(
            GuestsCompanion(
              qrPayload: const Value('{"id":"TAMU-003","nama":"Ahmad"}'),
              nama: const Value('Ahmad'),
              instansi: const Value('CV XYZ'),
              noMeja: const Value('10'),
              scannedAt: Value(DateTime.now().millisecondsSinceEpoch),
              createdAt: Value(DateTime.now().millisecondsSinceEpoch),
            ),
          );

      final guests = await database.select(database.guests).get();
      expect(guests.length, 3);
      for (final guest in guests) {
        expect(guest.customFields, '{}');
      }
    });
  });

  group('Database Schema v6', () {
    test('checkinAt column exists and defaults to null', () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      await database
          .into(database.guests)
          .insert(
            GuestsCompanion(
              qrPayload: const Value('{"id":"TAMU-001"}'),
              nama: const Value('Budi'),
              scannedAt: Value(DateTime.now().millisecondsSinceEpoch),
              createdAt: Value(DateTime.now().millisecondsSinceEpoch),
            ),
          );
      final guest = await database.select(database.guests).getSingle();
      expect(guest.checkinAt, equals(null));
      expect(database.schemaVersion, 6);
      await database.close();
    });

    test(
      'onUpgrade v5->v6 adds checkin_at and preserves existing data',
      () async {
        final dir = await Directory.systemTemp.createTemp(
          'hadir_migration_v5_v6',
        );
        final file = File('${dir.path}/v5.db');
        try {
          // Build a v5 database on disk and stamp user_version = 5.
          final raw = NativeDatabase(file);
          await raw.ensureOpen(_TestExecutorUser(5));
          await raw.runCustom(
            'CREATE TABLE guests ('
            'id INTEGER PRIMARY KEY AUTOINCREMENT,'
            'qr_payload TEXT UNIQUE NOT NULL,'
            'nama TEXT NOT NULL,'
            'instansi TEXT,'
            'no_meja TEXT,'
            'kehadiran INTEGER,'
            'scanned_at INTEGER NOT NULL,'
            'created_at INTEGER NOT NULL,'
            'custom_fields TEXT NOT NULL DEFAULT \'{}\','
            'id_unik TEXT'
            ')',
          );
          await raw.runCustom(
            'CREATE TABLE app_settings ('
            'key TEXT PRIMARY KEY NOT NULL,'
            'value TEXT NOT NULL'
            ')',
          );
          await raw.runCustom(
            'INSERT INTO guests (qr_payload, nama, instansi, no_meja, '
            'kehadiran, scanned_at, created_at, custom_fields, id_unik) VALUES '
            '(\'{"id":"TAMU-001"}\', \'Budi\', \'PT ABC\', \'5\', 1, '
            '1000, 900, \'{}\', \'UNIK-1\')',
          );
          await raw.close();

          // Opening with AppDatabase (schemaVersion 6) runs onUpgrade(5->6).
          final database = AppDatabase.forTesting(NativeDatabase(file));
          final guest = await database.select(database.guests).getSingle();
          expect(database.schemaVersion, 6);
          expect(guest.nama, 'Budi');
          expect(guest.instansi, 'PT ABC');
          expect(guest.idUnik, 'UNIK-1');
          expect(guest.checkinAt, equals(null));

          final columns = await database
              .customSelect('PRAGMA table_info(guests)')
              .get();
          expect(
            columns.any((row) => row.read<String>('name') == 'checkin_at'),
            isTrue,
          );
          await database.close();
        } finally {
          await dir.delete(recursive: true);
        }
      },
    );
  });

  group('Database Migration v1->v2', () {
    test('migration SQL adds customFields column with default', () async {
      // Test the migration SQL directly using raw SQLite
      final executor = NativeDatabase.memory();
      final user = _TestExecutorUser();
      await executor.ensureOpen(user);

      // Create v1 schema
      await executor.runCustom(
        'CREATE TABLE guests ('
        'id INTEGER PRIMARY KEY AUTOINCREMENT,'
        'qr_payload TEXT UNIQUE NOT NULL,'
        'nama TEXT NOT NULL,'
        'instansi TEXT,'
        'no_meja TEXT,'
        'scanned_at INTEGER NOT NULL,'
        'created_at INTEGER NOT NULL'
        ')',
      );
      await executor.runCustom(
        'INSERT INTO guests (qr_payload, nama, instansi, no_meja, scanned_at, created_at) VALUES '
        '(\'{"id":"TAMU-001","nama":"Budi"}\', \'Budi\', \'PT ABC\', \'5\', \'1000\', \'1000\')',
      );

      // Verify v1 schema - no custom_fields column
      final columnsBefore = await executor.runSelect(
        'PRAGMA table_info(guests)',
        [],
      );
      final hasCustomFieldsBefore = columnsBefore.any(
        (row) => row['name'] == 'custom_fields',
      );
      expect(hasCustomFieldsBefore, isFalse);

      // Run migration: add customFields column
      await executor.runCustom(
        'ALTER TABLE guests ADD COLUMN custom_fields TEXT NOT NULL DEFAULT \'{}\'',
      );

      // Verify v2 schema - has custom_fields column
      final columnsAfter = await executor.runSelect(
        'PRAGMA table_info(guests)',
        [],
      );
      Map<String, Object?>? customFieldsColumn;
      for (final row in columnsAfter) {
        if (row['name'] == 'custom_fields') {
          customFieldsColumn = row;
          break;
        }
      }
      expect(customFieldsColumn, isNot(equals(null)));
      expect(customFieldsColumn!['dflt_value'], '\'{}\'');

      // Verify existing data has default
      final guests = await executor.runSelect(
        'SELECT custom_fields FROM guests',
        [],
      );
      expect(guests.length, 1);
      expect(guests.first['custom_fields'], '{}');

      await executor.close();
    });
  });
}
