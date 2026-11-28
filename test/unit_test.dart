// Unit tests for QrPayload

import 'package:flutter_test/flutter_test.dart';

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
      expect(p1, isNot(equals(p3)));
    });
  });
}