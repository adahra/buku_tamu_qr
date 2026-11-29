// Unit tests for QrPayload

import 'package:flutter_test/flutter_test.dart';

import 'package:registrasi_tamu/core/utils/csv_exporter.dart';
import 'package:registrasi_tamu/data/database/app_database.dart';
import 'package:registrasi_tamu/domain/models/guest.dart';
import 'package:registrasi_tamu/domain/models/qr_payload.dart';

void main() {
  group('QrPayload', () {
    test('fromJson creates correct object from valid JSON string', () {
      final jsonString = '{"id":"TAMU-001","nama":"Budi","instansi":"PT ABC","noMeja":"5"}';
      
      final payload = QrPayload.fromJson(jsonString);
      
      expect(payload.id, 'TAMU-001');
      expect(payload.nama, 'Budi');
      expect(payload.instansi, 'PT ABC');
      expect(payload.noMeja, '5');
    });

    test('fromJson handles missing optional fields', () {
      final jsonString = '{"id":"TAMU-002","nama":"Siti"}';
      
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

  group('exportGuestsToCsv', () {
    test('returns header only when guest list is empty', () {
      final result = exportGuestsToCsv([]);
      expect(result.trim(), 'id,nama,instansi,no_meja,scanned_at');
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
      expect(lines[0], 'id,nama,instansi,no_meja,scanned_at');
      expect(lines[1], '1,Budi,PT ABC,5,2026-11-30 10:30:00');
      expect(lines[2], '2,Siti,,,2026-11-30 10:30:00');
    });
  });
}