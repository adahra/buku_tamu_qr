import 'dart:convert';
import 'dart:typed_data';

import 'package:encrypt/encrypt.dart' as enc;

import 'package:hadir/domain/models/guest.dart';

/// Protokol sinkronisasi P2P Hadir.
///
/// File ini murni Dart (hanya `dart:convert`): tidak memakai `dart:io` atau
/// plugin apa pun sehingga bisa diuji di `flutter test`.

const String _syncFormat = 'hadir_sync';
const int _syncVersion = 1;

/// Mengkodekan daftar tamu menjadi payload snapshot sinkronisasi.
///
/// Format: `{"format":"hadir_sync","v":1,"guests":[{...}]}`.
/// Waktu disimpan sebagai epoch milliseconds; `customFields` sebagai string
/// JSON (`'{}'` bila null).
String encodeSyncPayload(Iterable<GuestModel> guests) {
  return jsonEncode({
    'format': _syncFormat,
    'v': _syncVersion,
    'guests': guests
        .map(
          (g) => {
            'qrPayload': g.qrPayload,
            'nama': g.nama,
            'instansi': g.instansi,
            'noMeja': g.noMeja,
            'kehadiran': g.kehadiran,
            'idUnik': g.idUnik,
            'checkinAt': g.checkinAt?.millisecondsSinceEpoch,
            'scannedAt': g.scannedAt.millisecondsSinceEpoch,
            'createdAt': g.createdAt.millisecondsSinceEpoch,
            'customFields': g.customFields == null
                ? '{}'
                : jsonEncode(g.customFields),
          },
        )
        .toList(),
  });
}

/// Mendekode payload snapshot sinkronisasi menjadi daftar [GuestModel].
///
/// Semua tamu hasil decode memakai `id: 0` karena id lokal tidak ikut
/// disinkronkan. Melempar [FormatException] bila format/versi/tipe field
/// tidak valid atau `qrPayload` duplikat.
List<GuestModel> decodeSyncPayload(String json) {
  final dynamic decoded;
  try {
    decoded = jsonDecode(json);
  } on FormatException {
    throw const FormatException('Payload sinkron bukan JSON yang valid');
  }
  if (decoded is! Map) {
    throw const FormatException('Payload sinkron harus berupa object JSON');
  }
  if (decoded['format'] != _syncFormat) {
    throw const FormatException('Format payload sinkron tidak dikenal');
  }
  if (decoded['v'] != _syncVersion) {
    throw const FormatException('Versi payload sinkron tidak didukung');
  }
  final guestsRaw = decoded['guests'];
  if (guestsRaw is! List) {
    throw const FormatException(
      'Field guests pada payload sinkron tidak valid',
    );
  }

  final seenQr = <String>{};
  final guests = <GuestModel>[];
  for (final item in guestsRaw) {
    if (item is! Map) {
      throw const FormatException('Item tamu pada payload sinkron tidak valid');
    }
    final qrPayload = item['qrPayload'];
    final nama = item['nama'];
    final scannedAt = item['scannedAt'];
    final createdAt = item['createdAt'];
    if (qrPayload is! String || qrPayload.isEmpty) {
      throw const FormatException('Field qrPayload tamu tidak valid');
    }
    if (nama is! String) {
      throw const FormatException('Field nama tamu tidak valid');
    }
    if (scannedAt is! int) {
      throw const FormatException('Field scannedAt tamu tidak valid');
    }
    if (createdAt is! int) {
      throw const FormatException('Field createdAt tamu tidak valid');
    }

    final instansi = _optionalString(item, 'instansi');
    final noMeja = _optionalString(item, 'noMeja');
    final kehadiran = _optionalBool(item, 'kehadiran');
    final idUnikRaw = _optionalString(item, 'idUnik');
    final idUnik = idUnikRaw == null || idUnikRaw.isEmpty ? null : idUnikRaw;
    final checkinAt = _optionalInt(item, 'checkinAt');

    if (!seenQr.add(qrPayload)) {
      throw FormatException(
        'qrPayload duplikat dalam payload sinkron: $qrPayload',
      );
    }

    guests.add(
      GuestModel(
        id: 0,
        qrPayload: qrPayload,
        nama: nama,
        instansi: instansi,
        noMeja: noMeja,
        kehadiran: kehadiran,
        idUnik: idUnik,
        checkinAt: checkinAt == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(checkinAt),
        scannedAt: DateTime.fromMillisecondsSinceEpoch(scannedAt),
        createdAt: DateTime.fromMillisecondsSinceEpoch(createdAt),
        customFields: _decodeCustomFields(item['customFields']),
      ),
    );
  }
  return guests;
}

String? _optionalString(Map item, String key) {
  if (!item.containsKey(key) || item[key] == null) return null;
  final value = item[key];
  if (value is! String) {
    throw FormatException('Field $key tamu harus berupa teks');
  }
  return value;
}

bool? _optionalBool(Map item, String key) {
  if (!item.containsKey(key) || item[key] == null) return null;
  final value = item[key];
  if (value is! bool) {
    throw FormatException('Field $key tamu harus berupa boolean');
  }
  return value;
}

int? _optionalInt(Map item, String key) {
  if (!item.containsKey(key) || item[key] == null) return null;
  final value = item[key];
  if (value is! int) {
    throw FormatException('Field $key tamu harus berupa angka bulat');
  }
  return value;
}

Map<String, dynamic>? _decodeCustomFields(dynamic raw) {
  if (raw == null) return null;
  if (raw is! String) {
    throw const FormatException('Field customFields tamu harus berupa string');
  }
  if (raw.isEmpty || raw == '{}') return null;
  final dynamic parsed;
  try {
    parsed = jsonDecode(raw);
  } on FormatException {
    throw const FormatException('Field customFields tamu bukan JSON valid');
  }
  if (parsed is! Map) {
    throw const FormatException('Field customFields tamu harus berupa object');
  }
  return Map<String, dynamic>.from(parsed);
}

/// Informasi pairing dari QR yang ditampilkan tuan rumah.
class PairingInfo {
  final List<String> ips;
  final int port;
  final String token;

  const PairingInfo({
    required this.ips,
    required this.port,
    required this.token,
  });
}

/// Mengkodekan QR pairing: `{"type":"hadir_sync","v":1,"ips":[...],"port":int,"token":String}`.
String encodePairingQr({
  required List<String> ips,
  required int port,
  required String token,
}) {
  if (ips.isEmpty) {
    throw ArgumentError.value(ips, 'ips', 'Daftar IP tidak boleh kosong');
  }
  if (ips.any((ip) => ip.trim().isEmpty)) {
    throw ArgumentError.value(ips, 'ips', 'Daftar IP berisi alamat kosong');
  }
  if (port < 1 || port > 65535) {
    throw ArgumentError.value(port, 'port', 'Port harus 1-65535');
  }
  if (token.isEmpty) {
    throw ArgumentError.value(token, 'token', 'Token tidak boleh kosong');
  }
  return jsonEncode({
    'type': _syncFormat,
    'v': _syncVersion,
    'ips': ips,
    'port': port,
    'token': token,
  });
}

/// Mendekode QR pairing. Melempar [FormatException] bila bukan QR pairing
/// `hadir_sync` yang valid (termasuk QR tamu biasa atau QR acak).
PairingInfo decodePairingQr(String raw) {
  final dynamic decoded;
  try {
    decoded = jsonDecode(raw);
  } on FormatException {
    throw const FormatException('QR pairing bukan JSON yang valid');
  }
  if (decoded is! Map) {
    throw const FormatException('QR pairing harus berupa object JSON');
  }
  if (decoded['type'] != _syncFormat) {
    throw const FormatException('QR bukan QR pairing Hadir');
  }
  if (decoded['v'] != _syncVersion) {
    throw const FormatException('Versi QR pairing tidak didukung');
  }
  final ipsRaw = decoded['ips'];
  if (ipsRaw is! List || ipsRaw.isEmpty) {
    throw const FormatException('Daftar IP pada QR pairing kosong');
  }
  final ips = <String>[];
  for (final ip in ipsRaw) {
    if (ip is! String || ip.trim().isEmpty) {
      throw const FormatException('Daftar IP pada QR pairing tidak valid');
    }
    ips.add(ip);
  }
  final port = decoded['port'];
  if (port is! int || port < 1 || port > 65535) {
    throw const FormatException('Port pada QR pairing tidak valid');
  }
  final token = decoded['token'];
  if (token is! String || token.isEmpty) {
    throw const FormatException('Token pada QR pairing tidak valid');
  }
  return PairingInfo(ips: ips, port: port, token: token);
}

// ---------------------------------------------------------------------------
// Enkripsi payload sinkron (AES-256-CBC) dengan kunci turunan token sesi.

const String _encPrefix = 'hadir_sync_enc';
const String _encVersion = 'v1';

enc.Key _deriveKey(String token) {
  final bytes = utf8.encode(token);
  if (bytes.isEmpty) {
    throw const FormatException('Token sinkron kosong');
  }
  final out = Uint8List(32);
  for (var i = 0; i < out.length; i++) {
    out[i] = bytes[i % bytes.length];
  }
  return enc.Key(out);
}

/// Mengenkripsi [plainText] dengan AES-256-CBC dan kunci turunan [token].
/// Format keluaran: `hadir_sync_enc:v1:<ivBase64>:<cipherBase64>`.
String encryptSyncPayload(String plainText, String token) {
  final iv = enc.IV.fromSecureRandom(16);
  final encrypter = enc.Encrypter(
    enc.AES(_deriveKey(token), mode: enc.AESMode.cbc),
  );
  final encrypted = encrypter.encrypt(plainText, iv: iv);
  return '$_encPrefix:$_encVersion:${iv.base64}:${encrypted.base64}';
}

/// Mendekripsi payload hasil [encryptSyncPayload] memakai [token].
/// Melempar [FormatException] bila format salah atau token tidak cocok.
String decryptSyncPayload(String body, String token) {
  final parts = body.trim().split(':');
  if (parts.length != 4 || parts[0] != _encPrefix || parts[1] != _encVersion) {
    throw const FormatException('Format payload sinkron tidak dikenal');
  }
  try {
    final iv = enc.IV.fromBase64(parts[2]);
    final encrypted = enc.Encrypted.fromBase64(parts[3]);
    final encrypter = enc.Encrypter(
      enc.AES(_deriveKey(token), mode: enc.AESMode.cbc),
    );
    return encrypter.decrypt(encrypted, iv: iv);
  } on FormatException {
    rethrow;
  } catch (_) {
    throw const FormatException(
      'Payload sinkron tidak bisa didekripsi (token tidak cocok)',
    );
  }
}

/// Encode daftar tamu lalu enkripsi dengan [token].
String encodeEncryptedSyncPayload(Iterable<GuestModel> guests, String token) =>
    encryptSyncPayload(encodeSyncPayload(guests), token);

/// Dekripsi payload sinkron lalu decode daftar tamu.
List<GuestModel> decodeEncryptedSyncPayload(String body, String token) =>
    decodeSyncPayload(decryptSyncPayload(body, token));
