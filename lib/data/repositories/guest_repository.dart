import 'package:drift/drift.dart';
import 'package:registrasi_tamu/core/models/filter_params.dart';
import 'package:registrasi_tamu/data/database/app_database.dart';
import 'package:registrasi_tamu/domain/models/guest.dart';
import 'package:registrasi_tamu/domain/models/qr_payload.dart';

class GuestRepository {
  final AppDatabase _db;

  GuestRepository(this._db);

  /// Menyimpan tamu dari QR payload.
  /// - Jika sudah ada (berdasarkan `qrPayload` JSON), data diperbarui dan
  ///   `isDuplicate` bernilai `true`.
  /// - Jika baru, diinsert dan `isDuplicate` bernilai `false`.
  Future<({GuestModel guest, bool isDuplicate})> upsertFromQr(QrPayload payload) async {
    final now = DateTime.now();
    final epochMs = now.millisecondsSinceEpoch;
    final qrJson = payload.toJson();

    // Cek apakah sudah ada berdasarkan payload JSON (unique constraint)
    final existing = await (_db.select(_db.guests)
          ..where((t) => t.qrPayload.equals(qrJson)))
        .getSingleOrNull();

    if (existing != null) {
      await (_db.update(_db.guests)..where((t) => t.id.equals(existing.id))).write(
        GuestsCompanion(
          qrPayload: Value(qrJson),
          nama: Value(payload.nama ?? existing.nama),
          instansi: Value(payload.instansi),
          noMeja: Value(payload.noMeja),
          scannedAt: Value(epochMs),
        ),
      );
      return (
        guest: GuestModel(
          id: existing.id,
          qrPayload: qrJson,
          nama: payload.nama ?? existing.nama,
          instansi: payload.instansi,
          noMeja: payload.noMeja,
          scannedAt: now,
          createdAt: DateTime.fromMillisecondsSinceEpoch(existing.createdAt),
        ),
        isDuplicate: true,
      );
    }

    final companion = GuestsCompanion(
      qrPayload: Value(qrJson),
      nama: Value(payload.nama ?? ''),
      instansi: Value(payload.instansi),
      noMeja: Value(payload.noMeja),
      scannedAt: Value(epochMs),
      createdAt: Value(epochMs),
    );

    final id = await _db.into(_db.guests).insert(companion);

    return (
      guest: GuestModel(
        id: id,
        qrPayload: qrJson,
        nama: payload.nama ?? '',
        instansi: payload.instansi,
        noMeja: payload.noMeja,
        scannedAt: now,
        createdAt: now,
      ),
      isDuplicate: false,
    );
  }

  Future<List<GuestModel>> getAll({int? limit, int? offset}) async {
    final query = _db.select(_db.guests)
      ..orderBy([(t) => OrderingTerm.desc(t.scannedAt)]);
    if (limit != null) query.limit(limit, offset: offset);
    final rows = await query.get();
    return rows.map(GuestModel.fromDrift).toList();
  }

  Future<int> count() async {
    final rows = await _db.select(_db.guests).get();
    return rows.length;
  }

  Future<int> deleteById(int id) async {
    return (_db.delete(_db.guests)..where((t) => t.id.equals(id))).go();
  }

  Future<int> deleteAll() async {
    return _db.delete(_db.guests).go();
  }

  Future<List<GuestModel>> getFiltered(FilterParams params) async {
    var query = _db.select(_db.guests)
      ..orderBy([(t) => OrderingTerm.desc(t.scannedAt)]);

    final conditions = <Expression<bool> Function(Guests)>[];

    if (params.searchQuery != null && params.searchQuery!.isNotEmpty) {
      final search = params.searchQuery!.toLowerCase();
      conditions.add(
        (g) => g.nama.lower().like('%$search%') | g.instansi.lower().like('%$search%'),
      );
    }

    if (params.kehadiranFilter != null) {
      if (params.kehadiranFilter!) {
        conditions.add((g) => g.scannedAt.equalsExp(g.createdAt).not());
      } else {
        conditions.add((g) => g.scannedAt.equalsExp(g.createdAt));
      }
    }

    if (params.dateRangeStart != null) {
      final startMs = params.dateRangeStart!.millisecondsSinceEpoch;
      conditions.add((g) => g.scannedAt.isBiggerOrEqualValue(startMs));
    }

    if (params.dateRangeEnd != null) {
      final endMs = params.dateRangeEnd!.millisecondsSinceEpoch;
      conditions.add((g) => g.scannedAt.isSmallerOrEqualValue(endMs));
    }

    if (params.noMejaFilter != null) {
      if (params.noMejaFilter!) {
        conditions.add((g) => g.noMeja.isNotNull() & g.noMeja.isNotValue(''));
      } else {
        conditions.add((g) => g.noMeja.isNull() | g.noMeja.equals(''));
      }
    }

    if (conditions.isNotEmpty) {
      query = query..where((t) => Expression.and(conditions.map((c) => c(t)).toList()));
    }

    if (params.limit != null) {
      query.limit(params.limit!, offset: params.offset);
    }

    final rows = await query.get();
    return rows.map(GuestModel.fromDrift).toList();
  }

  Future<int> countFiltered(FilterParams params) async {
    var query = _db.selectOnly(_db.guests)
      ..addColumns([_db.guests.id.count()]);

    final conditions = <Expression<bool>>[];

    if (params.searchQuery != null && params.searchQuery!.isNotEmpty) {
      final search = params.searchQuery!.toLowerCase();
      conditions.add(
        (_db.guests.nama).lower().like('%$search%') |
        (_db.guests.instansi).lower().like('%$search%'),
      );
    }

    if (params.kehadiranFilter != null) {
      if (params.kehadiranFilter!) {
        conditions.add(_db.guests.scannedAt.equalsExp(_db.guests.createdAt).not());
      } else {
        conditions.add(_db.guests.scannedAt.equalsExp(_db.guests.createdAt));
      }
    }

    if (params.dateRangeStart != null) {
      final startMs = params.dateRangeStart!.millisecondsSinceEpoch;
      conditions.add(_db.guests.scannedAt.isBiggerOrEqualValue(startMs));
    }

    if (params.dateRangeEnd != null) {
      final endMs = params.dateRangeEnd!.millisecondsSinceEpoch;
      conditions.add(_db.guests.scannedAt.isSmallerOrEqualValue(endMs));
    }

    if (params.noMejaFilter != null) {
      if (params.noMejaFilter!) {
        conditions.add(_db.guests.noMeja.isNotNull() & _db.guests.noMeja.isNotValue(''));
      } else {
        conditions.add(_db.guests.noMeja.isNull() | _db.guests.noMeja.equals(''));
      }
    }

    if (conditions.isNotEmpty) {
      query = query..where(Expression.and(conditions));
    }

    final result = await query.getSingle();
    return result.read(_db.guests.id.count()) ?? 0;
  }
}