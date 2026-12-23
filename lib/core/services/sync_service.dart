import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:hadir/core/utils/sync_protocol.dart';
import 'package:hadir/data/repositories/guest_repository.dart';
import 'package:hadir/domain/models/guest.dart';

/// Kesalahan yang bisa ditampilkan ke pengguna saat sinkronisasi gagal.
class SyncException implements Exception {
  final String message;
  const SyncException(this.message);

  @override
  String toString() => 'SyncException: $message';
}

/// Sesi tuan rumah sinkronisasi yang sedang aktif.
class SyncHostSession {
  final String qrData;
  final List<String> ips;
  final int port;
  final Stream<MergeResult> results;
  final Future<void> Function() _onStop;
  Future<void>? _stopFuture;

  SyncHostSession(this.qrData, this.ips, this.port, this.results, this._onStop);

  /// Menutup server host dan stream hasil merge. Aman dipanggil berulang.
  Future<void> stop() => _stopFuture ??= _onStop();
}

class _HostState {
  final HttpServer server;
  final StreamController<MergeResult> results;
  final String token;
  Future<void>? _stopFuture;

  _HostState({
    required this.server,
    required this.results,
    required this.token,
  });

  Future<void> stop() => _stopFuture ??= _stopInternal();

  Future<void> _stopInternal() async {
    try {
      await server.close(force: true);
    } catch (e) {
      debugPrint('SyncService: gagal menutup server host: $e');
    }
    if (!results.isClosed) {
      try {
        await results.close();
      } catch (e) {
        debugPrint('SyncService: gagal menutup stream hasil: $e');
      }
    }
  }
}

class SyncService {
  static const int _maxPayloadBytes = 10 * 1024 * 1024;
  static const Duration _connectTimeout = Duration(seconds: 2);
  static const Duration _responseTimeout = Duration(seconds: 15);
  static const String _tokenHeader = 'X-Sync-Token';

  final GuestRepository _repo;
  _HostState? _host;
  final Set<HttpClient> _clients = <HttpClient>{};

  SyncService(this._repo);

  /// Memulai server HTTP lokal dan mengembalikan sesi host beserta QR pairing.
  Future<SyncHostSession> startHost({
    List<String>? ipsOverride,
    InternetAddress? bindAddress,
  }) async {
    final ips = ipsOverride != null
        ? List<String>.from(ipsOverride)
        : await _discoverIps();
    if (ips.isEmpty) {
      throw const SyncException('Nyalakan hotspot dulu');
    }

    final previous = _host;
    _host = null;
    if (previous != null) await previous.stop();

    final server = await HttpServer.bind(
      bindAddress ?? InternetAddress.anyIPv4,
      0,
    );
    final controller = StreamController<MergeResult>.broadcast();
    final token = _generateToken();

    final String qrData;
    try {
      qrData = encodePairingQr(ips: ips, port: server.port, token: token);
    } catch (e) {
      await server.close(force: true);
      await controller.close();
      throw SyncException('Alamat IP tidak valid: $e');
    }

    final state = _HostState(server: server, results: controller, token: token);
    _host = state;

    server.listen((request) {
      unawaited(_handleRequest(request, state));
    });

    return SyncHostSession(
      qrData,
      List<String>.unmodifiable(ips),
      server.port,
      controller.stream,
      () async {
        if (identical(_host, state)) _host = null;
        await state.stop();
      },
    );
  }

  /// Bergabung ke host berdasarkan QR pairing: kirim data lokal lalu merge
  /// snapshot dari host. Mengembalikan hasil merge di sisi pemanggil.
  Future<MergeResult> joinWithQr(String rawQr) async {
    final PairingInfo info;
    try {
      info = decodePairingQr(rawQr);
    } on FormatException catch (e) {
      throw SyncException(e.message);
    }

    final payload = encodeEncryptedSyncPayload(
      await _repo.getAll(),
      info.token,
    );
    Object? lastError;

    for (final ip in info.ips) {
      final client = HttpClient()..connectionTimeout = _connectTimeout;
      _clients.add(client);

      ({int status, String body})? exchange;
      try {
        exchange = await _sendSyncRequest(
          client,
          info,
          ip,
          payload,
        ).timeout(_responseTimeout);
      } on IOException catch (e) {
        lastError = e;
        debugPrint('SyncService: gagal terhubung ke $ip: $e');
      } on TimeoutException catch (e) {
        lastError = e;
        debugPrint('SyncService: timeout terhubung ke $ip: $e');
      } catch (e) {
        lastError = e;
        debugPrint('SyncService: gagal sinkron ke $ip: $e');
      } finally {
        _clients.remove(client);
        client.close(force: true);
      }

      if (exchange == null) continue;

      if (exchange.status == 200) {
        final List<GuestModel> incoming;
        try {
          incoming = decodeEncryptedSyncPayload(exchange.body, info.token);
        } on FormatException catch (e) {
          throw SyncException(e.message);
        }
        return _repo.mergeGuests(incoming);
      }
      if (exchange.status == 401) {
        throw const SyncException('Token sinkronisasi ditolak');
      }
      throw SyncException('Sinkronisasi gagal (HTTP ${exchange.status})');
    }

    if (lastError != null) {
      debugPrint('SyncService: semua kandidat IP gagal: $lastError');
    }
    throw const SyncException(
      'Tidak bisa terhubung ke HP tuan rumah. Pastikan kedua HP satu hotspot '
      'dan menu Tuan Rumah masih terbuka.',
    );
  }

  /// Menutup server host dan semua client HTTP yang masih aktif.
  Future<void> stop() async {
    final host = _host;
    _host = null;
    if (host != null) await host.stop();

    final clients = _clients.toList();
    _clients.clear();
    for (final client in clients) {
      client.close(force: true);
    }
  }

  Future<({int status, String body})> _sendSyncRequest(
    HttpClient client,
    PairingInfo info,
    String ip,
    String payload,
  ) async {
    final uri = Uri(scheme: 'http', host: ip, port: info.port, path: '/sync');
    final request = await client.postUrl(uri);
    request.headers.set(_tokenHeader, info.token);
    request.headers.contentType = ContentType.json;
    request.write(payload);
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    return (status: response.statusCode, body: body);
  }

  Future<void> _handleRequest(HttpRequest request, _HostState state) async {
    try {
      if (request.uri.path != '/sync') {
        await request.drain<void>();
        await _sendJson(request.response, 404, {'error': 'not_found'});
        return;
      }
      if (request.method != 'POST') {
        await request.drain<void>();
        await _sendJson(request.response, 404, {'error': 'not_found'});
        return;
      }

      final token = request.headers.value(_tokenHeader);
      if (token == null || token != state.token) {
        await request.drain<void>();
        await _sendJson(request.response, 401, {'error': 'token'});
        return;
      }

      final String body;
      try {
        final raw = await _readBody(request);
        if (raw == null) {
          await _sendJson(request.response, 413, {'error': 'too_large'});
          return;
        }
        body = raw;
      } on FormatException catch (e) {
        await _sendJson(request.response, 400, {'error': 'payload'});
        debugPrint('SyncService: body bukan UTF-8 valid: $e');
        return;
      }

      final List<GuestModel> incoming;
      try {
        incoming = decodeEncryptedSyncPayload(body, state.token);
      } on FormatException catch (e) {
        await _sendJson(request.response, 400, {
          'error': 'payload',
          'message': e.message,
        });
        return;
      }

      final result = await _repo.mergeGuests(incoming);
      final snapshot = await _repo.getAll();
      if (!state.results.isClosed) state.results.add(result);

      request.response.statusCode = 200;
      request.response.headers.contentType = ContentType.json;
      request.response.write(encodeEncryptedSyncPayload(snapshot, state.token));
      await request.response.close();
    } catch (e, st) {
      debugPrint('SyncService: error menangani request: $e\n$st');
      try {
        await _sendJson(request.response, 500, {'error': 'server'});
      } catch (_) {
        // Respons mungkin sudah ditutup; abaikan.
      }
    }
  }

  /// Membaca body request hingga batas [_maxPayloadBytes].
  /// Mengembalikan null bila body melebihi batas (stream tetap di-drain).
  Future<String?> _readBody(HttpRequest request) async {
    var tooLarge = request.contentLength > _maxPayloadBytes;
    var total = 0;
    final builder = BytesBuilder(copy: false);

    await for (final chunk in request) {
      total += chunk.length;
      if (!tooLarge && total > _maxPayloadBytes) {
        tooLarge = true;
        builder.clear();
      }
      if (!tooLarge) builder.add(chunk);
    }

    if (tooLarge) return null;
    return utf8.decode(builder.takeBytes());
  }

  Future<void> _sendJson(HttpResponse response, int status, Object body) async {
    response.statusCode = status;
    response.headers.contentType = ContentType.json;
    response.write(jsonEncode(body));
    await response.close();
  }

  String _generateToken() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  Future<List<String>> _discoverIps() async {
    final ips = <String>[];
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
      );
      for (final interface in interfaces) {
        for (final address in interface.addresses) {
          if (address.isLoopback) continue;
          if (!ips.contains(address.address)) ips.add(address.address);
        }
      }
    } on IOException catch (e) {
      debugPrint('SyncService: gagal membaca daftar jaringan: $e');
    }
    ips.sort((a, b) => _ipPriority(a).compareTo(_ipPriority(b)));
    return ips;
  }

  int _ipPriority(String ip) {
    if (ip.startsWith('192.168.')) return 0;
    if (ip.startsWith('10.')) return 1;
    final parts = ip.split('.');
    if (parts.length == 4 && parts[0] == '172') {
      final second = int.tryParse(parts[1]);
      if (second != null && second >= 16 && second <= 31) return 2;
    }
    return 3;
  }
}
