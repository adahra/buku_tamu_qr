import 'package:registrasi_tamu/data/database/app_database.dart';

class GuestModel {
  final int id;
  final String qrPayload;
  final String nama;
  final String? instansi;
  final String? noMeja;
  final DateTime scannedAt;
  final DateTime createdAt;

  GuestModel({
    required this.id,
    required this.qrPayload,
    required this.nama,
    this.instansi,
    this.noMeja,
    required this.scannedAt,
    required this.createdAt,
  });

  factory GuestModel.fromDrift(Guest guest) {
    return GuestModel(
      id: guest.id,
      qrPayload: guest.qrPayload,
      nama: guest.nama,
      instansi: guest.instansi,
      noMeja: guest.noMeja,
      scannedAt: DateTime.fromMillisecondsSinceEpoch(guest.scannedAt),
      createdAt: DateTime.fromMillisecondsSinceEpoch(guest.createdAt),
    );
  }

  Guest toDrift() {
    return Guest(
      id: id,
      qrPayload: qrPayload,
      nama: nama,
      instansi: instansi,
      noMeja: noMeja,
      scannedAt: scannedAt.millisecondsSinceEpoch,
      createdAt: createdAt.millisecondsSinceEpoch,
    );
  }

  @override
  String toString() => 'GuestModel(id: $id, nama: $nama, instansi: $instansi, noMeja: $noMeja, scannedAt: $scannedAt)';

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
          scannedAt == other.scannedAt &&
          createdAt == other.createdAt;

  @override
  int get hashCode => Object.hash(id, qrPayload, nama, instansi, noMeja, scannedAt, createdAt);
}