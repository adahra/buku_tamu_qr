import 'dart:convert';

import 'package:hadir/data/database/app_database.dart';
import 'package:hadir/domain/models/qr_payload.dart';

class GuestModel {
  final int id;
  final String qrPayload;
  final String nama;
  final String? instansi;
  final String? noMeja;
  final bool? kehadiran;
  final String? idUnik;
  final DateTime? checkinAt;
  final DateTime scannedAt;
  final DateTime createdAt;
  final Map<String, dynamic>? customFields;

  GuestModel({
    required this.id,
    required this.qrPayload,
    required this.nama,
    this.instansi,
    this.noMeja,
    this.kehadiran,
    this.idUnik,
    this.checkinAt,
    required this.scannedAt,
    required this.createdAt,
    this.customFields,
  });

  factory GuestModel.fromDrift(Guest guest) {
    Map<String, dynamic>? customFields;
    if (guest.customFields.isNotEmpty && guest.customFields != '{}') {
      customFields = jsonDecode(guest.customFields) as Map<String, dynamic>;
    }
    return GuestModel(
      id: guest.id,
      qrPayload: guest.qrPayload,
      nama: guest.nama,
      instansi: guest.instansi,
      noMeja: guest.noMeja,
      kehadiran: guest.kehadiran,
      idUnik: guest.idUnik,
      checkinAt: guest.checkinAt == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(guest.checkinAt!),
      scannedAt: DateTime.fromMillisecondsSinceEpoch(guest.scannedAt),
      createdAt: DateTime.fromMillisecondsSinceEpoch(guest.createdAt),
      customFields: customFields,
    );
  }

  Guest toDrift() {
    String customFieldsJson = '{}';
    if (customFields != null && customFields!.isNotEmpty) {
      customFieldsJson = jsonEncode(customFields);
    }
    return Guest(
      id: id,
      qrPayload: qrPayload,
      nama: nama,
      instansi: instansi,
      noMeja: noMeja,
      kehadiran: kehadiran,
      idUnik: idUnik,
      checkinAt: checkinAt?.millisecondsSinceEpoch,
      scannedAt: scannedAt.millisecondsSinceEpoch,
      createdAt: createdAt.millisecondsSinceEpoch,
      customFields: customFieldsJson,
    );
  }

  /// Membangun kembali [QrPayload] asli dari [qrPayload] (JSON kanonik).
  /// Dipakai saat QR tamu perlu dicetak ulang tanpa membungkus ID dua kali.
  QrPayload toQrPayload() => QrPayload.fromJson(qrPayload);

  @override
  String toString() =>
      'GuestModel(id: $id, idUnik: $idUnik, nama: $nama, instansi: $instansi, noMeja: $noMeja, kehadiran: $kehadiran, checkinAt: $checkinAt, scannedAt: $scannedAt, customFields: $customFields)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GuestModel &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          qrPayload == other.qrPayload &&
          nama == other.nama &&
          instansi == other.instansi &&
          noMeja == other.noMeja &&
          kehadiran == other.kehadiran &&
          idUnik == other.idUnik &&
          checkinAt == other.checkinAt &&
          scannedAt == other.scannedAt &&
          createdAt == other.createdAt &&
          _mapEquals(customFields, other.customFields);

  @override
  int get hashCode => Object.hash(
    id,
    qrPayload,
    nama,
    instansi,
    noMeja,
    kehadiran,
    idUnik,
    checkinAt,
    scannedAt,
    createdAt,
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
    int hash = 0;
    for (final entry in map.entries) {
      hash = (hash * 31) ^ entry.key.hashCode ^ entry.value.hashCode;
    }
    return hash;
  }
}
