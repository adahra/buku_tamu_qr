import 'dart:convert';

import 'package:hadir/core/utils/qr_crypto.dart';

class QrPayload {
  final String id;
  final String? idUnik;
  final String? nama;
  final String? instansi;
  final String? noMeja;
  final bool? kehadiran;
  final Map<String, dynamic>? customFields;

  QrPayload({
    required this.id,
    this.idUnik,
    this.nama,
    this.instansi,
    this.noMeja,
    this.kehadiran,
    this.customFields,
  });

  factory QrPayload.fromJson(String encryptedOrJson) {
    final trimmed = encryptedOrJson.trim();
    final String decoded;

    // Explicit encrypted format check before attempting decryption.
    final RegExp encryptedPattern = RegExp(
      r'^[A-Za-z0-9+/]+={0,2}:[A-Za-z0-9+/]+={0,2}$',
    );

    if (encryptedPattern.hasMatch(trimmed)) {
      // Encrypted payload - attempt decryption.
      try {
        decoded = QrCrypto.decrypt(trimmed);
      } on FormatException catch (e) {
        throw FormatException('Gagal mendekripsi payload QR: ${e.message}');
      }
    } else if (trimmed.startsWith('{')) {
      // Plain JSON
      decoded = trimmed;
    } else {
      throw const FormatException(
        'Payload QR tidak valid: bukan JSON atau format terenkripsi',
      );
    }

    final Map<String, dynamic> map = jsonDecode(decoded);
    Map<String, dynamic>? customFields;
    if (map['customFields'] != null && map['customFields'] is Map) {
      customFields = Map<String, dynamic>.from(map['customFields'] as Map);
    }
    return QrPayload(
      id: map['id']?.toString() ?? '',
      idUnik: map['idUnik']?.toString(),
      nama: map['nama']?.toString(),
      instansi: map['instansi']?.toString(),
      noMeja: map['noMeja']?.toString(),
      kehadiran: _parseKehadiran(map['kehadiran']),
      customFields: customFields,
    );
  }

  static bool? _parseKehadiran(dynamic value) {
    if (value == null) return null;
    if (value is bool) return value;
    final str = value.toString().trim().toLowerCase();
    if (str == 'ya' || str == 'true' || str == '1' || str == 'yes') return true;
    if (str == 'tidak' || str == 'false' || str == '0' || str == 'no') {
      return false;
    }
    return null;
  }

  String toJson() {
    final map = <String, dynamic>{
      'id': id,
      if (idUnik != null) 'idUnik': idUnik,
      if (nama != null) 'nama': nama,
      if (instansi != null) 'instansi': instansi,
      if (noMeja != null) 'noMeja': noMeja,
      if (kehadiran != null) 'kehadiran': kehadiran,
    };
    if (customFields != null && customFields!.isNotEmpty) {
      map['customFields'] = customFields;
    }
    return jsonEncode(map);
  }

  /// Encrypts the JSON payload with AES-256 for QR code generation.
  String toQrString() => QrCrypto.encrypt(toJson());

  bool get isValid => id.isNotEmpty;

  @override
  String toString() =>
      'QrPayload(id: $id, idUnik: $idUnik, nama: $nama, instansi: $instansi, noMeja: $noMeja, kehadiran: $kehadiran, customFields: $customFields)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is QrPayload &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          idUnik == other.idUnik &&
          nama == other.nama &&
          instansi == other.instansi &&
          noMeja == other.noMeja &&
          kehadiran == other.kehadiran &&
          _mapEquals(customFields, other.customFields);

  @override
  int get hashCode => Object.hash(
    id,
    idUnik,
    nama,
    instansi,
    noMeja,
    kehadiran,
    _mapHash(customFields),
  );

  bool _mapEquals(Map<String, dynamic>? a, Map<String, dynamic>? b) {
    if (a == null && b == null) return true;
    if (a == null || b == null) return false;
    if (a.length != b.length) return false;
    for (final key in a.keys) {
      if (!b.containsKey(key) || a[key] != b[key]) return false;
    }
    return true;
  }

  int _mapHash(Map<String, dynamic>? map) {
    if (map == null) return 0;
    var hash = 0;
    for (final entry in map.entries) {
      hash = (hash * 31) ^ entry.key.hashCode ^ entry.value.hashCode;
    }
    return hash;
  }

  QrPayload copyWith({
    String? id,
    Object? idUnik = const _Unset(),
    Object? nama = const _Unset(),
    Object? instansi = const _Unset(),
    Object? noMeja = const _Unset(),
    Object? kehadiran = const _Unset(),
    Object? customFields = const _Unset(),
  }) {
    return QrPayload(
      id: id ?? this.id,
      idUnik: idUnik is _Unset ? this.idUnik : idUnik as String?,
      nama: nama is _Unset ? this.nama : nama as String?,
      instansi: instansi is _Unset ? this.instansi : instansi as String?,
      noMeja: noMeja is _Unset ? this.noMeja : noMeja as String?,
      kehadiran: kehadiran is _Unset ? this.kehadiran : kehadiran as bool?,
      customFields: customFields is _Unset
          ? this.customFields
          : customFields as Map<String, dynamic>?,
    );
  }
}

/// Sentinel untuk membedakan nilai null yang eksplisit dari "tidak diubah"
class _Unset {
  const _Unset();
}
