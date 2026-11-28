import 'dart:convert';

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

  factory QrPayload.fromJson(String jsonString) {
    final Map<String, dynamic> map = jsonDecode(jsonString);
    return QrPayload(
      id: map['id']?.toString() ?? '',
      nama: map['nama']?.toString(),
      instansi: map['instansi']?.toString(),
      noMeja: map['noMeja']?.toString(),
      kehadiran: map['kehadiran'] as bool?,
    );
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
    String? nama,
    String? instansi,
    String? noMeja,
    bool? kehadiran,
  }) {
    return QrPayload(
      id: id ?? this.id,
      nama: nama ?? this.nama,
      instansi: instansi ?? this.instansi,
      noMeja: noMeja ?? this.noMeja,
      kehadiran: kehadiran ?? this.kehadiran,
    );
  }
}