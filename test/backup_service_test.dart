import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/utils/backup_service.dart';
import 'package:hadir/data/database/app_database.dart';

Guest _guest({
  int id = 1,
  String qr = '{"id":"a"}',
  String nama = 'A',
  String? instansi,
  String? noMeja,
  bool? kehadiran,
  int scannedAt = 1000,
  int createdAt = 900,
  String customFields = '{}',
  int? checkinAt,
  String? idUnik,
}) {
  return Guest(
    id: id,
    qrPayload: qr,
    nama: nama,
    instansi: instansi,
    noMeja: noMeja,
    kehadiran: kehadiran,
    scannedAt: scannedAt,
    createdAt: createdAt,
    customFields: customFields,
    checkinAt: checkinAt,
    idUnik: idUnik,
  );
}

AppSetting _setting(String key, String value) =>
    AppSetting(key: key, value: value);

void main() {
  group('backup_service', () {
    test('round-trip preserves guests and settings', () {
      final json = buildBackupJson(
        appVersion: '1.0.0+1',
        schemaVersion: 4,
        guests: [
          _guest(
            id: 1,
            qr: '{"id":"1"}',
            nama: 'Budi',
            instansi: 'PT X',
            noMeja: '1',
            kehadiran: true,
            customFields: '{"vip":true}',
          ),
          _guest(
            id: 2,
            qr: '{"id":"2"}',
            nama: 'Siti',
            instansi: null,
            noMeja: null,
            kehadiran: null,
          ),
        ],
        settings: [
          _setting('app_pin', '654321'),
          _setting('app_version_seen', '1.0.0+1'),
        ],
      );
      final payload = parseBackupJson(json);
      expect(payload.guests.length, 2);
      expect(payload.settings.length, 2);
      expect(payload.guests[0].qrPayload, '{"id":"1"}');
      expect(payload.guests[0].nama, 'Budi');
      expect(payload.guests[0].instansi, 'PT X');
      expect(payload.guests[0].noMeja, '1');
      expect(payload.guests[0].kehadiran, true);
      expect(payload.guests[0].customFields, '{"vip":true}');
      expect(payload.guests[1].instansi, equals(null));
      expect(payload.guests[1].noMeja, equals(null));
      expect(payload.guests[1].kehadiran, equals(null));
      expect(payload.settings[0].key, 'app_pin');
      expect(payload.settings[0].value, '654321');
    });

    test('round-trip preserves checkinAt and idUnik; old backup without them still parses', () {
      final json = buildBackupJson(
        appVersion: '1.0.0+1',
        schemaVersion: 6,
        guests: [_guest(qr: '{"id":"1"}', checkinAt: 123456, idUnik: 'UNIK-1')],
        settings: const [],
      );
      final parsed = parseBackupJson(json);
      expect(parsed.guests.single.checkinAt, 123456);
      expect(parsed.guests.single.idUnik, 'UNIK-1');
      final old = jsonDecode(json) as Map<String, dynamic>;
      (old['guests'] as List).first.remove('checkinAt');
      (old['guests'] as List).first.remove('idUnik');
      final parsedOld = parseBackupJson(jsonEncode(old));
      expect(parsedOld.guests.single.checkinAt, isNull);
      expect(parsedOld.guests.single.idUnik, isNull);
    });

    test('rejects wrong format', () {
      expect(
        () => parseBackupJson(
          jsonEncode({
            'format': 'other',
            'formatVersion': 1,
            'guests': [],
            'appSettings': [],
          }),
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects wrong version', () {
      expect(
        () => parseBackupJson(
          jsonEncode({
            'format': 'hadir_backup',
            'formatVersion': 99,
            'guests': [],
            'appSettings': [],
          }),
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects duplicate qrPayload', () {
      final json = jsonEncode({
        'format': 'hadir_backup',
        'formatVersion': 1,
        'guests': [
          {
            'qrPayload': '{"id":"1"}',
            'nama': 'A',
            'scannedAt': 1,
            'createdAt': 1,
            'customFields': '{}',
          },
          {
            'qrPayload': '{"id":"1"}',
            'nama': 'B',
            'scannedAt': 2,
            'createdAt': 2,
            'customFields': '{}',
          },
        ],
        'appSettings': [],
      });
      expect(() => parseBackupJson(json), throwsA(isA<FormatException>()));
    });

    test('rejects missing required guest key', () {
      final json = jsonEncode({
        'format': 'hadir_backup',
        'formatVersion': 1,
        'guests': [
          {'nama': 'A', 'scannedAt': 1, 'createdAt': 1},
        ],
        'appSettings': [],
      });
      expect(() => parseBackupJson(json), throwsA(isA<FormatException>()));
    });
  });
}
