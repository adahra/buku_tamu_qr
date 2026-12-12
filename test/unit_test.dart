// Unit tests for QrPayload

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:hadir/core/models/filter_params.dart';
import 'package:hadir/core/utils/csv_exporter.dart';
import 'package:hadir/data/database/app_database.dart';
import 'package:drift/native.dart';
import 'package:hadir/data/repositories/guest_repository.dart';
import 'package:hadir/domain/models/qr_payload.dart';
import 'package:hadir/domain/models/guest.dart';

void main() {
  group('QrPayload', () {
    test('fromJson creates correct object from valid JSON string', () {
      const jsonString =
          '{"id":"TAMU-001","nama":"Budi","instansi":"PT ABC","noMeja":"5"}';

      final payload = QrPayload.fromJson(jsonString);

      expect(payload.id, 'TAMU-001');
      expect(payload.nama, 'Budi');
      expect(payload.instansi, 'PT ABC');
      expect(payload.noMeja, '5');
    });

    test('fromJson handles missing optional fields', () {
      const jsonString = '{"id":"TAMU-002","nama":"Siti"}';

      final payload = QrPayload.fromJson(jsonString);

      expect(payload.id, 'TAMU-002');
      expect(payload.nama, 'Siti');
      expect(payload.instansi, isNull);
      expect(payload.noMeja, isNull);
    });

    test('toJson serializes correctly', () {
      final payload = QrPayload(
        id: 'TAMU-003',
        nama: 'Ahmad',
        instansi: 'CV XYZ',
        noMeja: '10',
      );

      final jsonString = payload.toJson();

      expect(jsonString, contains('"id":"TAMU-003"'));
      expect(jsonString, contains('"nama":"Ahmad"'));
      expect(jsonString, contains('"instansi":"CV XYZ"'));
      expect(jsonString, contains('"noMeja":"10"'));
    });

    test('toJson omits null optional fields', () {
      final payload = QrPayload(id: 'TAMU-004', nama: 'Dewi');

      final jsonString = payload.toJson();

      expect(jsonString, contains('"id":"TAMU-004"'));
      expect(jsonString, contains('"nama":"Dewi"'));
      expect(jsonString, isNot(contains('instansi')));
      expect(jsonString, isNot(contains('noMeja')));
    });

    test('copyWith updates fields', () {
      final payload = QrPayload(id: 'TAMU-005', nama: 'Original');
      final updated = payload.copyWith(instansi: 'PT Test', noMeja: '1');

      expect(updated.id, 'TAMU-005');
      expect(updated.nama, 'Original');
      expect(updated.instansi, 'PT Test');
      expect(updated.noMeja, '1');
    });

    test('copyWith with no changes returns same values', () {
      final payload = QrPayload(id: 'TAMU-006', nama: 'Test', instansi: 'Corp');
      final same = payload.copyWith();

      expect(same.id, payload.id);
      expect(same.nama, payload.nama);
      expect(same.instansi, payload.instansi);
    });

    test('isValid returns true for non-empty id', () {
      final payload = QrPayload(id: 'TAMU-007');
      expect(payload.isValid, isTrue);
    });

    test('isValid returns false for empty id', () {
      final payload = QrPayload(id: '');
      expect(payload.isValid, isFalse);
    });

    test('equality works correctly', () {
      final p1 = QrPayload(id: 'TAMU-008', nama: 'User');
      final p2 = QrPayload(id: 'TAMU-008', nama: 'User');
      final p3 = QrPayload(id: 'TAMU-009', nama: 'User');

      expect(p1, equals(p2));
      expect(p1.hashCode, equals(p2.hashCode));
      expect(p1, isNot(equals(p3)));
    });

    test('fromJson throws FormatException on invalid JSON', () {
      expect(() => QrPayload.fromJson('not-valid-json'), throwsFormatException);
    });

    test('fromJson throws FormatException for malformed payload', () {
      const malformed = 'some random string without braces';
      expect(() => QrPayload.fromJson(malformed), throwsFormatException);
    });

    test('fromJson throws FormatException when decryption fails', () {
      const invalidEncrypted = 'not-valid-base64:more-not-valid';
      expect(
        () => QrPayload.fromJson(invalidEncrypted),
        throwsA(isA<FormatException>()),
      );
    });
  });
  group('QrPayload customFields', () {
    test('fromJson parses customFields from JSON', () {
      const jsonString =
          '{"id":"TAMU-001","nama":"Budi","customFields":{"company":"PT ABC","role":"Manager"}}';

      final payload = QrPayload.fromJson(jsonString);

      expect(payload.customFields, isNotNull);
      expect(payload.customFields!['company'], 'PT ABC');
      expect(payload.customFields!['role'], 'Manager');
    });

    test('fromJson handles missing customFields', () {
      const jsonString = '{"id":"TAMU-002","nama":"Siti"}';

      final payload = QrPayload.fromJson(jsonString);

      expect(payload.customFields, isNull);
    });

    test('toJson includes customFields when non-empty', () {
      final payload = QrPayload(
        id: 'TAMU-003',
        nama: 'Ahmad',
        customFields: {'company': 'CV XYZ', 'department': 'IT'},
      );

      final jsonString = payload.toJson();
      final map = jsonDecode(jsonString);

      expect(map['customFields'], isNotNull);
      expect(map['customFields']['company'], 'CV XYZ');
      expect(map['customFields']['department'], 'IT');
    });

    test('toJson omits customFields when null or empty', () {
      final payload1 = QrPayload(id: 'TAMU-004', nama: 'Dewi');
      final payload2 = QrPayload(id: 'TAMU-005', nama: 'Eko', customFields: {});

      final json1 = payload1.toJson();
      final json2 = payload2.toJson();

      expect(json1, isNot(contains('customFields')));
      expect(json2, isNot(contains('customFields')));
    });

    test('copyWith updates customFields', () {
      final payload = QrPayload(id: 'TAMU-006', nama: 'Test');
      final updated = payload.copyWith(customFields: {'key': 'value'});

      expect(updated.customFields, isNotNull);
      expect(updated.customFields!['key'], 'value');
    });

    test('equality includes customFields', () {
      final p1 = QrPayload(
        id: 'TAMU-007',
        nama: 'User',
        customFields: {'a': '1'},
      );
      final p2 = QrPayload(
        id: 'TAMU-007',
        nama: 'User',
        customFields: {'a': '1'},
      );
      final p3 = QrPayload(
        id: 'TAMU-007',
        nama: 'User',
        customFields: {'a': '2'},
      );

      expect(p1, equals(p2));
      expect(p1, isNot(equals(p3)));
    });
  });

  group('GuestModel customFields', () {
    final scannedAt = DateTime.fromMillisecondsSinceEpoch(1700000000000);
    final createdAt = DateTime.fromMillisecondsSinceEpoch(1700000001000);

    test('fromDrift parses customFields JSON correctly', () {
      final driftGuest = Guest(
        id: 1,
        qrPayload: '{"id":"TAMU-001","nama":"Budi"}',
        nama: 'Budi',
        instansi: 'PT ABC',
        noMeja: '5',
        scannedAt: scannedAt.millisecondsSinceEpoch,
        createdAt: createdAt.millisecondsSinceEpoch,
        customFields: '{"company":"PT ABC","role":"Manager"}',
      );

      final model = GuestModel.fromDrift(driftGuest);

      expect(model.customFields, isNotNull);
      expect(model.customFields!['company'], 'PT ABC');
      expect(model.customFields!['role'], 'Manager');
    });

    test('fromDrift handles empty customFields', () {
      final driftGuest = Guest(
        id: 2,
        qrPayload: '{"id":"TAMU-002","nama":"Siti"}',
        nama: 'Siti',
        instansi: null,
        noMeja: null,
        scannedAt: scannedAt.millisecondsSinceEpoch,
        createdAt: createdAt.millisecondsSinceEpoch,
        customFields: '{}',
      );

      final model = GuestModel.fromDrift(driftGuest);

      expect(model.customFields, isNull);
    });

    test('toDrift serializes customFields to JSON', () {
      final model = GuestModel(
        id: 3,
        qrPayload: '{"id":"TAMU-003","nama":"Ahmad"}',
        nama: 'Ahmad',
        scannedAt: scannedAt,
        createdAt: createdAt,
        customFields: {'company': 'CV XYZ', 'department': 'IT'},
      );

      final driftGuest = model.toDrift();

      expect(driftGuest.customFields, '{"company":"CV XYZ","department":"IT"}');
    });

    test('toQrPayload mengembalikan payload asli, bukan membungkus JSON', () {
      final model = GuestModel(
        id: 6,
        qrPayload:
            '{"id":"TAMU-006","idUnik":"uuid-6","nama":"Fajar","noMeja":"B2"}',
        nama: 'Fajar',
        scannedAt: scannedAt,
        createdAt: createdAt,
      );

      final payload = model.toQrPayload();

      expect(payload.id, 'TAMU-006');
      expect(payload.idUnik, 'uuid-6');
      expect(payload.nama, 'Fajar');
      expect(payload.noMeja, 'B2');
      // QR terenkripsi yang dicetak harus bisa dibaca kembali sebagai payload asli.
      expect(QrPayload.fromJson(payload.toQrString()), payload);
    });

    test('toDrift handles null/empty customFields', () {
      final model1 = GuestModel(
        id: 4,
        qrPayload: '{"id":"TAMU-004","nama":"Dewi"}',
        nama: 'Dewi',
        scannedAt: scannedAt,
        createdAt: createdAt,
        customFields: null,
      );
      final model2 = GuestModel(
        id: 5,
        qrPayload: '{"id":"TAMU-005","nama":"Eko"}',
        nama: 'Eko',
        scannedAt: scannedAt,
        createdAt: createdAt,
        customFields: {},
      );

      expect(model1.toDrift().customFields, '{}');
      expect(model2.toDrift().customFields, '{}');
    });

    test('equality includes customFields', () {
      final g1 = GuestModel(
        id: 1,
        qrPayload: '{"id":"TAMU-001"}',
        nama: 'Budi',
        scannedAt: scannedAt,
        createdAt: createdAt,
        customFields: {'a': '1'},
      );
      final g2 = GuestModel(
        id: 1,
        qrPayload: '{"id":"TAMU-001"}',
        nama: 'Budi',
        scannedAt: scannedAt,
        createdAt: createdAt,
        customFields: {'a': '1'},
      );
      final g3 = GuestModel(
        id: 1,
        qrPayload: '{"id":"TAMU-001"}',
        nama: 'Budi',
        scannedAt: scannedAt,
        createdAt: createdAt,
        customFields: {'a': '2'},
      );

      expect(g1, equals(g2));
      expect(g1, isNot(equals(g3)));
    });
  });

  group('GuestModel', () {
    final scannedAt = DateTime.fromMillisecondsSinceEpoch(1700000000000);
    final createdAt = DateTime.fromMillisecondsSinceEpoch(1700000001000);

    test('fromDrift converts Drift Guest row to GuestModel', () {
      final driftGuest = Guest(
        id: 1,
        qrPayload: '{"id":"TAMU-001","nama":"Budi"}',
        nama: 'Budi',
        instansi: 'PT ABC',
        noMeja: '5',
        scannedAt: scannedAt.millisecondsSinceEpoch,
        createdAt: createdAt.millisecondsSinceEpoch,
        customFields: '{}',
      );
      final model = GuestModel.fromDrift(driftGuest);

      expect(model.id, 1);
      expect(model.qrPayload, '{"id":"TAMU-001","nama":"Budi"}');
      expect(model.nama, 'Budi');
      expect(model.instansi, 'PT ABC');
      expect(model.noMeja, '5');
      expect(model.scannedAt, scannedAt);
      expect(model.createdAt, createdAt);
    });

    test('toDrift converts GuestModel back to Drift Guest row', () {
      final model = GuestModel(
        id: 2,
        qrPayload: '{"id":"TAMU-002","nama":"Siti"}',
        nama: 'Siti',
        instansi: null,
        noMeja: null,
        scannedAt: scannedAt,
        createdAt: createdAt,
      );

      final driftGuest = model.toDrift();

      expect(driftGuest.id, 2);
      expect(driftGuest.qrPayload, '{"id":"TAMU-002","nama":"Siti"}');
      expect(driftGuest.nama, 'Siti');
      expect(driftGuest.instansi, isNull);
      expect(driftGuest.noMeja, isNull);
      expect(driftGuest.scannedAt, scannedAt.millisecondsSinceEpoch);
      expect(driftGuest.createdAt, createdAt.millisecondsSinceEpoch);
    });

    test('equality and hashCode work correctly', () {
      final g1 = GuestModel(
        id: 1,
        qrPayload: '{"id":"TAMU-001"}',
        nama: 'Budi',
        scannedAt: scannedAt,
        createdAt: createdAt,
      );
      final g2 = GuestModel(
        id: 1,
        qrPayload: '{"id":"TAMU-001"}',
        nama: 'Budi',
        scannedAt: scannedAt,
        createdAt: createdAt,
      );
      final g3 = GuestModel(
        id: 2,
        qrPayload: '{"id":"TAMU-002"}',
        nama: 'Siti',
        scannedAt: scannedAt,
        createdAt: createdAt,
      );

      expect(g1, equals(g2));
      expect(g1.hashCode, equals(g2.hashCode));
      expect(g1, isNot(equals(g3)));
    });
  });

  group('FilterParams - sort', () {
    test('defaults to scannedAt descending', () {
      const params = FilterParams();
      expect(params.sortBy, SortField.scannedAt);
      expect(params.sortAsc, isFalse);
    });

    test('copyWith updates sort fields', () {
      const params = FilterParams();
      final updated = params.copyWith(sortBy: SortField.nama, sortAsc: true);
      expect(updated.sortBy, SortField.nama);
      expect(updated.sortAsc, isTrue);
      expect(updated.searchQuery, isNull);
    });

    test('equality and hashCode include sort', () {
      const a = FilterParams(sortBy: SortField.instansi, sortAsc: true);
      const b = FilterParams(sortBy: SortField.instansi, sortAsc: true);
      const c = FilterParams(sortBy: SortField.instansi, sortAsc: false);
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(c)));
    });
  });

  group('exportGuestsToCsv', () {
    test('returns header only when guest list is empty', () {
      final result = exportGuestsToCsv([]);
      expect(
        result.trim(),
        'id,id_unik,nama,instansi,no_meja,kehadiran,scanned_at',
      );
    });

    test('encodes guest list with optional fields and null values', () {
      final scannedAt = DateTime(2026, 11, 30, 10, 30, 0);
      final guests = [
        GuestModel(
          id: 1,
          qrPayload: '{"id":"TAMU-001"}',
          nama: 'Budi',
          instansi: 'PT ABC',
          noMeja: '5',
          kehadiran: true,
          scannedAt: scannedAt,
          createdAt: scannedAt,
        ),
        GuestModel(
          id: 2,
          qrPayload: '{"id":"TAMU-002"}',
          nama: 'Siti',
          instansi: null,
          noMeja: null,
          scannedAt: scannedAt,
          createdAt: scannedAt,
        ),
      ];

      final result = exportGuestsToCsv(guests);
      final lines = result.trim().split('\n');

      expect(lines.length, 3);
      expect(lines[0], 'id,id_unik,nama,instansi,no_meja,kehadiran,scanned_at');
      expect(lines[1], '1,,Budi,PT ABC,5,ya,2026-11-30T10:30:00.000');
      expect(lines[2], '2,,Siti,,,,2026-11-30T10:30:00.000');
    });
  });
  group('GuestRepository PIN', () {
    late AppDatabase db;
    late GuestRepository repo;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      repo = GuestRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('getPin returns default 123456 when not set', () async {
      final pin = await repo.getPin();
      expect(pin, '123456');
    });

    test('savePin and getPin roundtrip', () async {
      await repo.savePin('654321');
      final pin = await repo.getPin();
      expect(pin, '654321');
    });

    test('savePin overwrites existing PIN', () async {
      await repo.savePin('111111');
      await repo.savePin('222222');
      final pin = await repo.getPin();
      expect(pin, '222222');
    });
  });
}
