import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/services/sync_service.dart';
import 'package:hadir/core/utils/sync_protocol.dart';
import 'package:hadir/data/database/app_database.dart';
import 'package:hadir/data/repositories/guest_repository.dart';
import 'package:hadir/domain/models/guest.dart';

void main() {
  late AppDatabase dbA;
  late AppDatabase dbB;
  late GuestRepository repoA;
  late GuestRepository repoB;
  final services = <SyncService>[];

  const qrTamu1 =
      '{"id":"T1","idUnik":"U1","nama":"Tamu Satu","instansi":"PT A","noMeja":"1"}';
  const qrTamu2 =
      '{"id":"T2","idUnik":"U2","nama":"Tamu Dua","instansi":"PT B","noMeja":"2"}';

  setUp(() {
    dbA = AppDatabase.forTesting(NativeDatabase.memory());
    dbB = AppDatabase.forTesting(NativeDatabase.memory());
    repoA = GuestRepository(dbA);
    repoB = GuestRepository(dbB);
  });

  tearDown(() async {
    for (final service in services) {
      await service.stop();
    }
    services.clear();
    await dbA.close();
    await dbB.close();
  });

  SyncService makeService(GuestRepository repo) {
    final service = SyncService(repo);
    services.add(service);
    return service;
  }

  Future<int> seedGuest(
    AppDatabase db, {
    required String qrPayload,
    required String nama,
    required int scannedAt,
    required int createdAt,
    String? instansi,
    String? noMeja,
    bool? kehadiran,
    int? checkinAt,
    String? idUnik,
    String customFields = '{}',
  }) {
    return db
        .into(db.guests)
        .insert(
          GuestsCompanion(
            qrPayload: Value(qrPayload),
            nama: Value(nama),
            instansi: Value(instansi),
            noMeja: Value(noMeja),
            kehadiran: Value(kehadiran),
            checkinAt: Value(checkinAt),
            scannedAt: Value(scannedAt),
            createdAt: Value(createdAt),
            idUnik: Value(idUnik),
            customFields: Value(customFields),
          ),
        );
  }

  Map<String, Map<String, Object?>> normalizedSnapshot(
    List<GuestModel> guests,
  ) {
    return {
      for (final g in guests)
        g.idUnik ?? g.qrPayload: {
          'qrPayload': g.qrPayload,
          'nama': g.nama,
          'instansi': g.instansi,
          'noMeja': g.noMeja,
          'kehadiran': g.kehadiran,
          'idUnik': g.idUnik,
          'checkinAt': g.checkinAt?.millisecondsSinceEpoch,
          'scannedAt': g.scannedAt.millisecondsSinceEpoch,
          'createdAt': g.createdAt.millisecondsSinceEpoch,
          'customFields': g.customFields,
        },
    };
  }

  Future<void> waitFor(
    bool Function() condition, {
    Duration timeout = const Duration(seconds: 2),
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (!condition()) {
      if (DateTime.now().isAfter(deadline)) {
        fail('Timeout menunggu kondisi stream');
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  test('host + join menukar data dua arah dan kedua sisi sama', () async {
    await seedGuest(
      dbA,
      qrPayload: qrTamu1,
      nama: 'Tamu Satu',
      instansi: 'PT A',
      noMeja: '1',
      kehadiran: true,
      checkinAt: 1000,
      scannedAt: 500,
      createdAt: 400,
      idUnik: 'U1',
    );
    await seedGuest(
      dbB,
      qrPayload: qrTamu2,
      nama: 'Tamu Dua',
      instansi: 'PT B',
      noMeja: '2',
      kehadiran: true,
      checkinAt: 2000,
      scannedAt: 1500,
      createdAt: 1400,
      idUnik: 'U2',
    );
    await seedGuest(
      dbB,
      qrPayload: qrTamu1,
      nama: 'Tamu Satu',
      instansi: 'PT A',
      noMeja: '1',
      kehadiran: false,
      scannedAt: 500,
      createdAt: 400,
      idUnik: 'U1',
    );

    final host = makeService(repoA);
    final joiner = makeService(repoB);
    final session = await host.startHost(
      ipsOverride: ['127.0.0.1'],
      bindAddress: InternetAddress.loopbackIPv4,
    );

    final result = await joiner.joinWithQr(session.qrData);

    expect(result.added + result.updated, greaterThan(0));
    expect(await repoA.count(), 2);
    expect(await repoB.count(), 2);

    final guestsA = await repoA.getAll();
    final guestsB = await repoB.getAll();
    for (final guests in [guestsA, guestsB]) {
      final tamu1 = guests.where((g) => g.idUnik == 'U1').toList();
      expect(tamu1, hasLength(1));
      expect(tamu1.single.kehadiran, isTrue);
      expect(tamu1.single.checkinAt?.millisecondsSinceEpoch, 1000);
    }
    expect(normalizedSnapshot(guestsA), normalizedSnapshot(guestsB));

    await session.stop();
    await host.stop();
    await joiner.stop();
  }, timeout: const Timeout(Duration(seconds: 10)));

  test('token salah ditolak 401 tanpa mengubah DB', () async {
    await seedGuest(
      dbA,
      qrPayload: qrTamu1,
      nama: 'Tamu Satu',
      kehadiran: true,
      checkinAt: 1000,
      scannedAt: 500,
      createdAt: 400,
      idUnik: 'U1',
    );
    await seedGuest(
      dbB,
      qrPayload: qrTamu2,
      nama: 'Tamu Dua',
      kehadiran: true,
      checkinAt: 2000,
      scannedAt: 1500,
      createdAt: 1400,
      idUnik: 'U2',
    );

    final host = makeService(repoA);
    final session = await host.startHost(
      ipsOverride: ['127.0.0.1'],
      bindAddress: InternetAddress.loopbackIPv4,
    );
    final payload = encodeSyncPayload(await repoB.getAll());

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 2);
    try {
      final request = await client.postUrl(
        Uri.parse('http://127.0.0.1:${session.port}/sync'),
      );
      request.headers.set('X-Sync-Token', 'token-salah');
      request.headers.contentType = ContentType.json;
      request.write(payload);
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();

      expect(response.statusCode, 401);
      expect(jsonDecode(body), {'error': 'token'});
    } finally {
      client.close(force: true);
    }
    expect(await repoA.count(), 1);
    expect((await repoA.getAll()).single.idUnik, 'U1');

    // joinWithQr dengan token salah juga memberi pesan jelas.
    final joiner = makeService(repoB);
    final badQr = encodePairingQr(
      ips: ['127.0.0.1'],
      port: session.port,
      token: 'token-salah',
    );
    await expectLater(
      joiner.joinWithQr(badQr),
      throwsA(
        isA<SyncException>().having(
          (e) => e.message,
          'message',
          'Token sinkronisasi ditolak',
        ),
      ),
    );
  }, timeout: const Timeout(Duration(seconds: 10)));

  test('host menerima join kedua dan event results mengalir', () async {
    await seedGuest(
      dbA,
      qrPayload: qrTamu1,
      nama: 'Tamu Satu',
      instansi: 'PT A',
      noMeja: '1',
      kehadiran: false,
      scannedAt: 500,
      createdAt: 400,
      idUnik: 'U1',
    );

    final host = makeService(repoA);
    final joiner = makeService(repoB);
    final session = await host.startHost(
      ipsOverride: ['127.0.0.1'],
      bindAddress: InternetAddress.loopbackIPv4,
    );
    final events = <MergeResult>[];
    final subscription = session.results.listen(events.add);
    try {
      final first = await joiner.joinWithQr(session.qrData);
      expect(first.added, 1);
      await waitFor(() => events.length == 1);
      expect(await repoA.count(), 1);
      expect(await repoB.count(), 1);

      // Ubah data tamu1 di B menjadi hadir, dan tambah tamu2 di B.
      await (dbB.update(dbB.guests)..where((t) => t.idUnik.equals('U1'))).write(
        const GuestsCompanion(kehadiran: Value(true), checkinAt: Value(3500)),
      );
      await seedGuest(
        dbB,
        qrPayload: qrTamu2,
        nama: 'Tamu Dua',
        instansi: 'PT B',
        noMeja: '2',
        kehadiran: true,
        checkinAt: 3000,
        scannedAt: 2500,
        createdAt: 2400,
        idUnik: 'U2',
      );

      final second = await joiner.joinWithQr(session.qrData);
      expect(second.added, 0);
      expect(second.unchanged, 2);
      await waitFor(() => events.length == 2);
      expect(events[1].added, 1);
      expect(events[1].updated, 1);

      final guestsA = await repoA.getAll();
      expect(guestsA, hasLength(2));
      final tamu1 = guestsA.firstWhere((g) => g.idUnik == 'U1');
      expect(tamu1.kehadiran, isTrue);
      expect(tamu1.checkinAt?.millisecondsSinceEpoch, 3500);
      final tamu2 = guestsA.firstWhere((g) => g.idUnik == 'U2');
      expect(tamu2.kehadiran, isTrue);
      expect(tamu2.checkinAt?.millisecondsSinceEpoch, 3000);
      expect(await repoB.count(), 2);
    } finally {
      await subscription.cancel();
    }
  }, timeout: const Timeout(Duration(seconds: 10)));

  test(
    'QR bukan pairing / koneksi ditolak memberi SyncException berpesan jelas',
    () async {
      final joiner = makeService(repoB);
      await expectLater(
        joiner.joinWithQr('{"id":"x"}'),
        throwsA(
          isA<SyncException>().having(
            (e) => e.message,
            'message',
            contains('QR'),
          ),
        ),
      );

      final temp = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final closedPort = temp.port;
      await temp.close();
      final qr = encodePairingQr(
        ips: ['127.0.0.1'],
        port: closedPort,
        token: 'token',
      );
      await expectLater(
        joiner.joinWithQr(qr),
        throwsA(
          isA<SyncException>().having(
            (e) => e.message,
            'message',
            contains('Tidak bisa terhubung'),
          ),
        ),
      );
    },
    timeout: const Timeout(Duration(seconds: 10)),
  );

  test('kandidat IP salah dilewati cepat lalu lanjut ke IP benar', () async {
    await seedGuest(
      dbA,
      qrPayload: qrTamu1,
      nama: 'Tamu Satu',
      kehadiran: true,
      checkinAt: 1000,
      scannedAt: 500,
      createdAt: 400,
      idUnik: 'U1',
    );
    final host = makeService(repoA);
    final joiner = makeService(repoB);
    final session = await host.startHost(
      ipsOverride: ['127.0.0.1'],
      bindAddress: InternetAddress.loopbackIPv4,
    );
    final token = decodePairingQr(session.qrData).token;
    final qr = encodePairingQr(
      ips: ['127.0.0.2', '127.0.0.1'],
      port: session.port,
      token: token,
    );

    final stopwatch = Stopwatch()..start();
    final result = await joiner.joinWithQr(qr);
    stopwatch.stop();

    expect(result.added, 1);
    expect(stopwatch.elapsed, lessThan(const Duration(seconds: 3)));
    expect(await repoB.count(), 1);
  }, timeout: const Timeout(Duration(seconds: 10)));

  test('stop menutup server sehingga koneksi berikutnya gagal', () async {
    final host = makeService(repoA);
    final joiner = makeService(repoB);
    final session = await host.startHost(
      ipsOverride: ['127.0.0.1'],
      bindAddress: InternetAddress.loopbackIPv4,
    );
    await session.stop();
    await host.stop();

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 2);
    try {
      await expectLater(
        client.postUrl(Uri.parse('http://127.0.0.1:${session.port}/sync')).then(
          (request) {
            request.write('{}');
            return request.close();
          },
        ),
        throwsA(isA<SocketException>()),
      );
    } finally {
      client.close(force: true);
    }

    await expectLater(
      joiner.joinWithQr(session.qrData),
      throwsA(isA<SyncException>()),
    );
  }, timeout: const Timeout(Duration(seconds: 10)));

  test('startHost tanpa IP tersedia melempar SyncException', () async {
    final host = makeService(repoA);
    await expectLater(
      host.startHost(ipsOverride: const []),
      throwsA(
        isA<SyncException>().having(
          (e) => e.message,
          'message',
          'Nyalakan hotspot dulu',
        ),
      ),
    );
  }, timeout: const Timeout(Duration(seconds: 10)));

  test('method/path selain POST /sync dibalas 404 tanpa mengubah DB', () async {
    await seedGuest(
      dbA,
      qrPayload: qrTamu1,
      nama: 'Tamu Satu',
      kehadiran: true,
      checkinAt: 1000,
      scannedAt: 500,
      createdAt: 400,
      idUnik: 'U1',
    );
    await seedGuest(
      dbB,
      qrPayload: qrTamu2,
      nama: 'Tamu Dua',
      kehadiran: true,
      checkinAt: 2000,
      scannedAt: 1500,
      createdAt: 1400,
      idUnik: 'U2',
    );
    final host = makeService(repoA);
    final session = await host.startHost(
      ipsOverride: ['127.0.0.1'],
      bindAddress: InternetAddress.loopbackIPv4,
    );
    final token = decodePairingQr(session.qrData).token;
    final payload = encodeSyncPayload(await repoB.getAll());
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 2);
    try {
      final getRequest = await client.getUrl(
        Uri.parse('http://127.0.0.1:${session.port}/sync'),
      );
      getRequest.headers.set('X-Sync-Token', token);
      final getResponse = await getRequest.close();
      await getResponse.drain<void>();
      expect(getResponse.statusCode, 404);

      final postRequest = await client.postUrl(
        Uri.parse('http://127.0.0.1:${session.port}/other'),
      );
      postRequest.headers.set('X-Sync-Token', token);
      postRequest.headers.contentType = ContentType.json;
      postRequest.write(payload);
      final postResponse = await postRequest.close();
      await postResponse.drain<void>();
      expect(postResponse.statusCode, 404);
    } finally {
      client.close(force: true);
    }
    expect(await repoA.count(), 1);
    expect((await repoA.getAll()).single.idUnik, 'U1');
  }, timeout: const Timeout(Duration(seconds: 10)));

  test('payload rusak dibalas 400 dan body > 10 MB dibalas 413', () async {
    await seedGuest(
      dbA,
      qrPayload: qrTamu1,
      nama: 'Tamu Satu',
      kehadiran: true,
      checkinAt: 1000,
      scannedAt: 500,
      createdAt: 400,
      idUnik: 'U1',
    );
    final host = makeService(repoA);
    final session = await host.startHost(
      ipsOverride: ['127.0.0.1'],
      bindAddress: InternetAddress.loopbackIPv4,
    );
    final token = decodePairingQr(session.qrData).token;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 2);
    try {
      Future<int> post(String body) async {
        final request = await client.postUrl(
          Uri.parse('http://127.0.0.1:${session.port}/sync'),
        );
        request.headers.set('X-Sync-Token', token);
        request.headers.contentType = ContentType.json;
        request.write(body);
        final response = await request.close();
        await response.drain<void>();
        return response.statusCode;
      }

      expect(await post('bukan json'), 400);

      final huge = List.filled(1024 * 1024 + 1, '0123456789').join();
      expect(await post(huge), 413);
    } finally {
      client.close(force: true);
    }
    expect(await repoA.count(), 1);
  }, timeout: const Timeout(Duration(seconds: 10)));

  test('payload sinkron terenkripsi di jaringan (bukan plaintext)', () async {
    await seedGuest(
      dbA,
      qrPayload: qrTamu1,
      nama: 'Tamu Satu',
      kehadiran: true,
      checkinAt: 1000,
      scannedAt: 500,
      createdAt: 400,
      idUnik: 'U1',
    );
    final host = makeService(repoA);
    final session = await host.startHost(
      ipsOverride: ['127.0.0.1'],
      bindAddress: InternetAddress.loopbackIPv4,
    );
    final token = decodePairingQr(session.qrData).token;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 2);
    try {
      final request = await client.postUrl(
        Uri.parse('http://127.0.0.1:${session.port}/sync'),
      );
      request.headers.set('X-Sync-Token', token);
      request.headers.contentType = ContentType.json;
      request.write(encodeEncryptedSyncPayload(await repoB.getAll(), token));
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();

      expect(response.statusCode, 200);
      expect(body.startsWith('hadir_sync_enc:v1:'), isTrue);
      expect(body.contains('Tamu Satu'), isFalse);
      final decoded = decodeEncryptedSyncPayload(body, token);
      expect(decoded.map((g) => g.idUnik), contains('U1'));

      // Plaintext dengan token valid kini ditolak.
      final plainRequest = await client.postUrl(
        Uri.parse('http://127.0.0.1:${session.port}/sync'),
      );
      plainRequest.headers.set('X-Sync-Token', token);
      plainRequest.headers.contentType = ContentType.json;
      plainRequest.write(encodeSyncPayload(await repoB.getAll()));
      final plainResponse = await plainRequest.close();
      await plainResponse.drain<void>();
      expect(plainResponse.statusCode, 400);
    } finally {
      client.close(force: true);
      await session.stop();
      await host.stop();
    }
  }, timeout: const Timeout(Duration(seconds: 10)));
}
