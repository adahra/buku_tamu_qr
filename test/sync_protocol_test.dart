import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/utils/sync_protocol.dart';
import 'package:hadir/domain/models/guest.dart';

void main() {
  GuestModel guest({
    int id = 7,
    String qrPayload = '{"id":"G-001","nama":"Budi"}',
    String nama = 'Budi',
    String? instansi = 'PT Maju',
    String? noMeja = '5',
    bool? kehadiran = true,
    String? idUnik = 'G-001',
    DateTime? checkinAt,
    DateTime? scannedAt,
    DateTime? createdAt,
    Map<String, dynamic>? customFields = const {'angkatan': '2020'},
  }) {
    return GuestModel(
      id: id,
      qrPayload: qrPayload,
      nama: nama,
      instansi: instansi,
      noMeja: noMeja,
      kehadiran: kehadiran,
      idUnik: idUnik,
      checkinAt: checkinAt,
      scannedAt:
          scannedAt ?? DateTime.fromMillisecondsSinceEpoch(1700000000000),
      createdAt:
          createdAt ?? DateTime.fromMillisecondsSinceEpoch(1699999999000),
      customFields: customFields,
    );
  }

  group('encodeSyncPayload / decodeSyncPayload', () {
    test('roundtrip mempertahankan semua field', () {
      final original = guest(
        checkinAt: DateTime.fromMillisecondsSinceEpoch(1700000123456),
      );

      final encoded = encodeSyncPayload([original]);
      final decoded = decodeSyncPayload(encoded);

      expect(decoded, hasLength(1));
      final g = decoded.single;
      expect(g.id, 0);
      expect(g.qrPayload, original.qrPayload);
      expect(g.nama, original.nama);
      expect(g.instansi, original.instansi);
      expect(g.noMeja, original.noMeja);
      expect(g.kehadiran, original.kehadiran);
      expect(g.idUnik, original.idUnik);
      expect(g.scannedAt, original.scannedAt);
      expect(g.createdAt, original.createdAt);
      expect(g.checkinAt, original.checkinAt);
      expect(g.customFields, original.customFields);
    });

    test('roundtrip dengan field opsional null dan customFields null', () {
      final original = guest(
        instansi: null,
        noMeja: null,
        kehadiran: null,
        idUnik: null,
        checkinAt: null,
        customFields: null,
      );

      final decoded = decodeSyncPayload(encodeSyncPayload([original]));

      final g = decoded.single;
      expect(g.instansi, isNull);
      expect(g.noMeja, isNull);
      expect(g.kehadiran, isNull);
      expect(g.idUnik, isNull);
      expect(g.checkinAt, isNull);
      expect(g.customFields, isNull);
    });

    test('payload dikodekan sesuai format hadir_sync v1', () {
      final encoded = encodeSyncPayload([
        guest(checkinAt: DateTime.fromMillisecondsSinceEpoch(1700000123456)),
      ]);
      final map = jsonDecode(encoded) as Map<String, dynamic>;

      expect(map['format'], 'hadir_sync');
      expect(map['v'], 1);
      final guests = map['guests'] as List;
      final raw = guests.single as Map<String, dynamic>;
      expect(raw['qrPayload'], isA<String>());
      expect(raw['nama'], 'Budi');
      expect(raw['instansi'], 'PT Maju');
      expect(raw['noMeja'], '5');
      expect(raw['kehadiran'], true);
      expect(raw['idUnik'], 'G-001');
      expect(raw['checkinAt'], 1700000123456);
      expect(raw['scannedAt'], 1700000000000);
      expect(raw['createdAt'], 1699999999000);
      expect(raw['customFields'], isA<String>());
      expect(jsonDecode(raw['customFields'] as String), {'angkatan': '2020'});
    });

    test('format bukan hadir_sync ditolak', () {
      final payload = jsonEncode({
        'format': 'hadir_backup',
        'v': 1,
        'guests': [],
      });
      expect(() => decodeSyncPayload(payload), throwsFormatException);
    });

    test('versi salah ditolak', () {
      final payload = jsonEncode({
        'format': 'hadir_sync',
        'v': 2,
        'guests': [],
      });
      expect(() => decodeSyncPayload(payload), throwsFormatException);
    });

    test('bukan JSON valid ditolak', () {
      expect(() => decodeSyncPayload('bukan json'), throwsFormatException);
    });

    test('guests bukan list ditolak', () {
      final payload = jsonEncode({
        'format': 'hadir_sync',
        'v': 1,
        'guests': 'salah',
      });
      expect(() => decodeSyncPayload(payload), throwsFormatException);
    });

    test('field guest wajib hilang ditolak', () {
      for (final field in ['qrPayload', 'nama', 'scannedAt', 'createdAt']) {
        final rawGuest = <String, dynamic>{
          'qrPayload': '{"id":"G-1"}',
          'nama': 'Budi',
          'scannedAt': 1700000000000,
          'createdAt': 1700000000000,
        };
        rawGuest.remove(field);
        final payload = jsonEncode({
          'format': 'hadir_sync',
          'v': 1,
          'guests': [rawGuest],
        });
        expect(
          () => decodeSyncPayload(payload),
          throwsFormatException,
          reason: 'field $field wajib',
        );
      }
    });

    test('tipe field guest salah ditolak', () {
      final payload = jsonEncode({
        'format': 'hadir_sync',
        'v': 1,
        'guests': [
          {
            'qrPayload': '{"id":"G-1"}',
            'nama': 'Budi',
            'scannedAt': '1700000000000',
            'createdAt': 1700000000000,
          },
        ],
      });
      expect(() => decodeSyncPayload(payload), throwsFormatException);
    });

    test('qrPayload duplikat ditolak', () {
      final payload = jsonEncode({
        'format': 'hadir_sync',
        'v': 1,
        'guests': [
          {
            'qrPayload': '{"id":"G-1"}',
            'nama': 'Budi',
            'scannedAt': 1700000000000,
            'createdAt': 1700000000000,
          },
          {
            'qrPayload': '{"id":"G-1"}',
            'nama': 'Budi Lain',
            'scannedAt': 1700000000001,
            'createdAt': 1700000000000,
          },
        ],
      });
      expect(() => decodeSyncPayload(payload), throwsFormatException);
    });

    test('customFields bukan string JSON ditolak', () {
      final payload = jsonEncode({
        'format': 'hadir_sync',
        'v': 1,
        'guests': [
          {
            'qrPayload': '{"id":"G-1"}',
            'nama': 'Budi',
            'scannedAt': 1700000000000,
            'createdAt': 1700000000000,
            'customFields': {'angkatan': '2020'},
          },
        ],
      });
      expect(() => decodeSyncPayload(payload), throwsFormatException);
    });

    test('daftar kosong roundtrip', () {
      final decoded = decodeSyncPayload(encodeSyncPayload([]));
      expect(decoded, isEmpty);
    });
  });

  group('encodePairingQr / decodePairingQr', () {
    test('roundtrip mempertahankan ips, port, token', () {
      final raw = encodePairingQr(
        ips: ['192.168.43.1', '10.0.0.5'],
        port: 45678,
        token: 'abc',
      );
      final info = decodePairingQr(raw);

      expect(info.ips, ['192.168.43.1', '10.0.0.5']);
      expect(info.port, 45678);
      expect(info.token, 'abc');
    });

    test('format QR pairing sesuai spesifikasi', () {
      final raw = encodePairingQr(
        ips: ['192.168.43.1'],
        port: 45678,
        token: 'abc',
      );
      final map = jsonDecode(raw) as Map<String, dynamic>;
      expect(map['type'], 'hadir_sync');
      expect(map['v'], 1);
      expect(map['ips'], ['192.168.43.1']);
      expect(map['port'], 45678);
      expect(map['token'], 'abc');
    });

    test('QR acak ditolak', () {
      expect(() => decodePairingQr('halo dunia'), throwsFormatException);
      expect(() => decodePairingQr('{"foo":"bar"}'), throwsFormatException);
    });

    test('QR tamu biasa ditolak', () {
      const guestQr = '{"id":"G-001","nama":"Budi","instansi":"PT Maju"}';
      expect(() => decodePairingQr(guestQr), throwsFormatException);
    });

    test('ips kosong ditolak', () {
      final raw = jsonEncode({
        'type': 'hadir_sync',
        'v': 1,
        'ips': [],
        'port': 45678,
        'token': 'abc',
      });
      expect(() => decodePairingQr(raw), throwsFormatException);
    });

    test('versi atau tipe salah ditolak', () {
      final wrongVersion = jsonEncode({
        'type': 'hadir_sync',
        'v': 2,
        'ips': ['192.168.43.1'],
        'port': 45678,
        'token': 'abc',
      });
      expect(() => decodePairingQr(wrongVersion), throwsFormatException);

      final wrongType = jsonEncode({
        'type': 'hadir_backup',
        'v': 1,
        'ips': ['192.168.43.1'],
        'port': 45678,
        'token': 'abc',
      });
      expect(() => decodePairingQr(wrongType), throwsFormatException);
    });

    test('port atau token tidak valid ditolak', () {
      final badPort = jsonEncode({
        'type': 'hadir_sync',
        'v': 1,
        'ips': ['192.168.43.1'],
        'port': '45678',
        'token': 'abc',
      });
      expect(() => decodePairingQr(badPort), throwsFormatException);

      final badToken = jsonEncode({
        'type': 'hadir_sync',
        'v': 1,
        'ips': ['192.168.43.1'],
        'port': 45678,
        'token': 123,
      });
      expect(() => decodePairingQr(badToken), throwsFormatException);
    });

    test('ips berisi non-string ditolak', () {
      final raw = jsonEncode({
        'type': 'hadir_sync',
        'v': 1,
        'ips': ['192.168.43.1', 5],
        'port': 45678,
        'token': 'abc',
      });
      expect(() => decodePairingQr(raw), throwsFormatException);
    });
  });

  group('enkripsi payload sinkron', () {
    test('roundtrip terenkripsi mempertahankan semua tamu', () {
      final guests = [
        guest(checkinAt: DateTime.fromMillisecondsSinceEpoch(1700000123456)),
      ];
      const token = 'token-sesi-rahasia-123';

      final body = encodeEncryptedSyncPayload(guests, token);
      expect(body.startsWith('hadir_sync_enc:v1:'), isTrue);
      expect(body.contains('Budi'), isFalse);
      expect(body.contains('hadir_sync"'), isFalse);

      final decoded = decodeEncryptedSyncPayload(body, token);
      expect(decoded, hasLength(1));
      expect(decoded.single.nama, 'Budi');
      expect(decoded.single.checkinAt, guests.single.checkinAt);
    });

    test('token salah atau cipher diubah ditolak dengan FormatException', () {
      final body = encodeEncryptedSyncPayload([guest()], 'token-benar');
      expect(
        () => decodeEncryptedSyncPayload(body, 'token-salah'),
        throwsFormatException,
      );

      final parts = body.split(':');
      final tampered =
          '${parts[0]}:${parts[1]}:${parts[2]}:${parts[3].substring(0, parts[3].length - 4)}AAAA';
      expect(
        () => decodeEncryptedSyncPayload(tampered, 'token-benar'),
        throwsFormatException,
      );
    });

    test('body plaintext atau format asing ditolak', () {
      final plain = encodeSyncPayload([guest()]);
      expect(
        () => decodeEncryptedSyncPayload(plain, 'token'),
        throwsFormatException,
      );
      expect(
        () => decryptSyncPayload('bukan format', 'token'),
        throwsFormatException,
      );
      expect(
        () => decryptSyncPayload('hadir_sync_enc:v2:a:b', 'token'),
        throwsFormatException,
      );
    });
  });
}
