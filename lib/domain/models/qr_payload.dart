import 'dart:convert';
import 'package:registrasi_tamu/core/utils/qr_crypto.dart';

class QrPayload {
  final String id;
  final String? nama;
  final String? instansi;
  final String? noMeja;
  final bool? kehadiran;

  QrPayload({
    required this.id,
    this.nama,
    this.instansi,
    this.noMeja,
    this.kehadiran,
  });

  factory QrPayload.fromJson(String encryptedOrJson) {
    // Deteksi plain JSON (terenkripsi berformat "<ivBase64>:<cipherBase64>", tidak diawali '{')
    final trimmed = encryptedOrJson.trimLeft();
    final String decoded;
    if (trimmed.startsWith('{')) {
      // Plain JSON — tidak perlu dekripsi
      decoded = encryptedOrJson;
    } else {
      // Coba dekripsi; jika gagal lempar FormatException
      decoded = QrCrypto.decrypt(encryptedOrJson);
    }
    final Map<String, dynamic> map = jsonDecode(decoded);
    return QrPayload(
      id: map['id']?.toString() ?? '',
      nama: map['nama']?.toString(),
      instansi: map['instansi']?.toString(),
      noMeja: map['noMeja']?.toString(),
      kehadiran: _parseKehadiran(map['kehadiran']),
    );
  }

  static bool? _parseKehadiran(dynamic value) {
    if (value == null) return null;
    if (value is bool) return value;
    final str = value.toString().trim().toLowerCase();
    if (str == 'ya' || str == 'true' || str == '1' || str == 'yes') return true;
    if (str == 'tidak' || str == 'false' || str == '0' || str == 'no') return false;
    return null;
  }

  String toJson() {
    return jsonEncode({
      'id': id,
      if (nama != null) 'nama': nama,
      if (instansi != null) 'instansi': instansi,
      if (noMeja != null) 'noMeja': noMeja,
      if (kehadiran != null) 'kehadiran': kehadiran,
    });
  }

  /// Encrypts the JSON payload with AES-256 for QR code generation.
  String toQrString() => QrCrypto.encrypt(toJson());

  bool get isValid => id.isNotEmpty;

  @override
  String toString() => 'QrPayload(id: $id, nama: $nama, instansi: $instansi, noMeja: $noMeja, kehadiran: $kehadiran)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is QrPayload &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          nama == other.nama &&
          instansi == other.instansi &&
          noMeja == other.noMeja &&
          kehadiran == other.kehadiran;

  @override
  int get hashCode => id.hashCode ^ nama.hashCode ^ instansi.hashCode ^ noMeja.hashCode ^ kehadiran.hashCode;

  QrPayload copyWith({
    String? id,
    Object? nama = const _Unset(),
    Object? instansi = const _Unset(),
    Object? noMeja = const _Unset(),
    Object? kehadiran = const _Unset(),
  }) {
    return QrPayload(
      id: id ?? this.id,
      nama: nama is _Unset ? this.nama : nama as String?,
      instansi: instansi is _Unset ? this.instansi : instansi as String?,
      noMeja: noMeja is _Unset ? this.noMeja : noMeja as String?,
      kehadiran: kehadiran is _Unset ? this.kehadiran : kehadiran as bool?,
    );
  }
}

/// Sentinel untuk membedakan nilai null yang eksplisit dari "tidak diubah"
class _Unset {
  const _Unset();
}