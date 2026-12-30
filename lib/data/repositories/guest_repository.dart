import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:hadir/core/models/filter_params.dart';
import 'package:hadir/data/database/app_database.dart';
import 'package:hadir/domain/models/guest.dart';
import 'package:hadir/core/utils/backup_service.dart';
import 'package:hadir/domain/models/qr_payload.dart';

sealed class CheckInResult {}

class CheckInSuccess extends CheckInResult {
  final GuestModel guest;
  CheckInSuccess(this.guest);
}

class CheckInAlready extends CheckInResult {
  final GuestModel guest;
  CheckInAlready(this.guest);
}

class CheckInNotFound extends CheckInResult {
  final QrPayload payload;
  CheckInNotFound(this.payload);
}

class MergeResult {
  final int added;
  final int updated;
  final int unchanged;
  const MergeResult({
    required this.added,
    required this.updated,
    required this.unchanged,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MergeResult &&
          added == other.added &&
          updated == other.updated &&
          unchanged == other.unchanged;

  @override
  int get hashCode => Object.hash(added, updated, unchanged);

  @override
  String toString() =>
      'MergeResult(added: $added, updated: $updated, unchanged: $unchanged)';
}

bool _kosong(String? s) => s == null || s.trim().isEmpty;

String? _normalizeIdUnik(String? idUnik) => _kosong(idUnik) ? null : idUnik;

bool _customFieldsKosong(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty || trimmed == '{}') return true;
  try {
    final decoded = jsonDecode(trimmed);
    return decoded is Map && decoded.isEmpty;
  } catch (_) {
    return false;
  }
}

int? _earliest(int? a, int? b) {
  if (a == null) return b;
  if (b == null) return a;
  return a <= b ? a : b;
}

/// Key AppSettings untuk waktu sinkronisasi P2P terakhir (epoch ms).
const String kLastSyncSettingKey = 'last_sync_at';

class GuestRepository {
  final AppDatabase _db;

  GuestRepository(this._db);

  /// Returns the ordering closure for [params.sortBy] in the requested direction.
  OrderingTerm Function($GuestsTable) buildOrderTerm(FilterParams params) {
    final asc = params.sortAsc;
    switch (params.sortBy) {
      case SortField.scannedAt:
        return (t) => asc
            ? OrderingTerm.asc(t.scannedAt)
            : OrderingTerm.desc(t.scannedAt);
      case SortField.nama:
        return (t) =>
            asc ? OrderingTerm.asc(t.nama) : OrderingTerm.desc(t.nama);
      case SortField.instansi:
        return (t) =>
            asc ? OrderingTerm.asc(t.instansi) : OrderingTerm.desc(t.instansi);
      case SortField.noMeja:
        return (t) =>
            asc ? OrderingTerm.asc(t.noMeja) : OrderingTerm.desc(t.noMeja);
      case SortField.createdAt:
        return (t) => asc
            ? OrderingTerm.asc(t.createdAt)
            : OrderingTerm.desc(t.createdAt);
    }
  }

  /// Menyimpan tamu dari QR payload.
  /// - Jika sudah ada (berdasarkan `idUnik` jika tersedia, atau `qrPayload` JSON),
  ///   data diperbarui dan `isDuplicate` bernilai `true`.
  /// - Jika baru, diinsert dan `isDuplicate` bernilai `false`.
  Future<({GuestModel guest, bool isDuplicate})> upsertFromQr(
    QrPayload payload,
  ) async {
    final now = DateTime.now();
    final epochMs = now.millisecondsSinceEpoch;
    final qrJson = payload.toJson();

    final Guest? existing = await _findExisting(payload);

    if (existing != null) {
      final newKehadiran = payload.kehadiran ?? existing.kehadiran;
      final newCheckinAt = (newKehadiran == true && existing.checkinAt == null)
          ? epochMs
          : existing.checkinAt;
      // Perbarui data lama (jika idUnik beda dari payload baru, tetap update scannedAt)
      final customFieldsJson = (payload.customFields?.isNotEmpty ?? false)
          ? jsonEncode(payload.customFields)
          : '{}';
      await (_db.update(
        _db.guests,
      )..where((t) => t.id.equals(existing.id))).write(
        GuestsCompanion(
          qrPayload: Value(qrJson),
          nama: Value(payload.nama ?? existing.nama),
          instansi: Value(payload.instansi),
          noMeja: Value(payload.noMeja),
          kehadiran: Value(newKehadiran),
          idUnik: Value(payload.idUnik ?? existing.idUnik),
          checkinAt: Value(newCheckinAt),
          scannedAt: Value(epochMs),
          customFields: Value(customFieldsJson),
        ),
      );
      return (
        guest: GuestModel(
          id: existing.id,
          qrPayload: qrJson,
          nama: payload.nama ?? existing.nama,
          instansi: payload.instansi,
          noMeja: payload.noMeja,
          kehadiran: newKehadiran,
          idUnik: payload.idUnik ?? existing.idUnik,
          checkinAt: newCheckinAt == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(newCheckinAt),
          scannedAt: now,
          createdAt: DateTime.fromMillisecondsSinceEpoch(existing.createdAt),
        ),
        isDuplicate: true,
      );
    }

    // Insert baru
    final checkinAtMs = payload.kehadiran == true ? epochMs : null;
    final customFieldsJson = (payload.customFields?.isNotEmpty ?? false)
        ? jsonEncode(payload.customFields)
        : '{}';
    final companion = GuestsCompanion(
      qrPayload: Value(qrJson),
      nama: Value(payload.nama ?? ''),
      instansi: Value(payload.instansi),
      noMeja: Value(payload.noMeja),
      kehadiran: Value(payload.kehadiran),
      idUnik: Value(payload.idUnik),
      checkinAt: Value(checkinAtMs),
      scannedAt: Value(epochMs),
      createdAt: Value(epochMs),
      customFields: Value(customFieldsJson),
    );

    final id = await _db.into(_db.guests).insert(companion);

    return (
      guest: GuestModel(
        id: id,
        qrPayload: qrJson,
        nama: payload.nama ?? '',
        instansi: payload.instansi,
        noMeja: payload.noMeja,
        kehadiran: payload.kehadiran,
        idUnik: payload.idUnik,
        checkinAt: checkinAtMs == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(checkinAtMs),
        scannedAt: now,
        createdAt: now,
      ),
      isDuplicate: false,
    );
  }

  Future<Guest?> _findExistingByIdUnikOrPayload(
    String? idUnik,
    String qrPayload,
  ) async {
    if (idUnik != null && idUnik.isNotEmpty) {
      final byIdUnik = await (_db.select(
        _db.guests,
      )..where((t) => t.idUnik.equals(idUnik))).getSingleOrNull();
      if (byIdUnik != null) return byIdUnik;
    }
    return (_db.select(
      _db.guests,
    )..where((t) => t.qrPayload.equals(qrPayload))).getSingleOrNull();
  }

  Future<Guest?> _findExisting(QrPayload payload) =>
      _findExistingByIdUnikOrPayload(payload.idUnik, payload.toJson());

  Future<CheckInResult> checkInByPayload(QrPayload payload) async {
    final existing = await _findExisting(payload);
    if (existing == null) return CheckInNotFound(payload);
    if (existing.kehadiran == true) {
      return CheckInAlready(GuestModel.fromDrift(existing));
    }
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    await (_db.update(
      _db.guests,
    )..where((t) => t.id.equals(existing.id))).write(
      GuestsCompanion(kehadiran: const Value(true), checkinAt: Value(nowMs)),
    );
    final updated = await (_db.select(
      _db.guests,
    )..where((t) => t.id.equals(existing.id))).getSingle();
    return CheckInSuccess(GuestModel.fromDrift(updated));
  }

  Future<MergeResult> mergeGuests(List<GuestModel> incoming) async {
    return _db.transaction(() async {
      var added = 0;
      var updated = 0;
      var unchanged = 0;

      final existingRows = await _db.select(_db.guests).get();
      final byIdUnik = <String, Guest>{};
      final byQrPayload = <String, Guest>{};
      for (final row in existingRows) {
        final key = _normalizeIdUnik(row.idUnik);
        if (key != null) byIdUnik[key] = row;
        byQrPayload[row.qrPayload] = row;
      }

      for (final inc in incoming) {
        final incomingIdUnik = _normalizeIdUnik(inc.idUnik);
        final existing =
            (incomingIdUnik != null ? byIdUnik[incomingIdUnik] : null) ??
            byQrPayload[inc.qrPayload];
        if (existing == null) {
          final incomingCf = (inc.customFields?.isEmpty ?? true)
              ? '{}'
              : jsonEncode(inc.customFields);
          final scanMs = inc.scannedAt.millisecondsSinceEpoch;
          final createMs = inc.createdAt.millisecondsSinceEpoch;
          final checkinMs = inc.checkinAt?.millisecondsSinceEpoch;
          final id = await _db
              .into(_db.guests)
              .insert(
                GuestsCompanion(
                  qrPayload: Value(inc.qrPayload),
                  nama: Value(inc.nama),
                  instansi: Value(inc.instansi),
                  noMeja: Value(inc.noMeja),
                  kehadiran: Value(inc.kehadiran),
                  idUnik: Value(incomingIdUnik),
                  checkinAt: Value(checkinMs),
                  scannedAt: Value(scanMs),
                  createdAt: Value(createMs),
                  customFields: Value(incomingCf),
                ),
              );
          final inserted = Guest(
            id: id,
            qrPayload: inc.qrPayload,
            nama: inc.nama,
            instansi: inc.instansi,
            noMeja: inc.noMeja,
            kehadiran: inc.kehadiran,
            scannedAt: scanMs,
            createdAt: createMs,
            customFields: incomingCf,
            idUnik: incomingIdUnik,
            checkinAt: checkinMs,
          );
          byQrPayload[inserted.qrPayload] = inserted;
          if (incomingIdUnik != null) byIdUnik[incomingIdUnik] = inserted;
          added++;
          continue;
        }

        final existingIdUnik = _normalizeIdUnik(existing.idUnik);
        final mergedNama = _kosong(existing.nama) && !_kosong(inc.nama)
            ? inc.nama
            : existing.nama;
        final mergedInstansi =
            _kosong(existing.instansi) && !_kosong(inc.instansi)
            ? inc.instansi
            : existing.instansi;
        final mergedNoMeja = _kosong(existing.noMeja) && !_kosong(inc.noMeja)
            ? inc.noMeja
            : existing.noMeja;
        final incomingCfNonEmpty = (inc.customFields?.isNotEmpty ?? false);
        final mergedCustomFields =
            _customFieldsKosong(existing.customFields) && incomingCfNonEmpty
            ? jsonEncode(inc.customFields)
            : existing.customFields;
        final mergedKehadiran =
            (inc.kehadiran == true && existing.kehadiran != true)
            ? true
            : existing.kehadiran;
        final mergedCheckinAt = _earliest(
          existing.checkinAt,
          inc.checkinAt?.millisecondsSinceEpoch,
        );
        final mergedIdUnik = existingIdUnik ?? incomingIdUnik;

        final changed =
            mergedNama != existing.nama ||
            mergedInstansi != existing.instansi ||
            mergedNoMeja != existing.noMeja ||
            mergedCustomFields != existing.customFields ||
            mergedKehadiran != existing.kehadiran ||
            mergedCheckinAt != existing.checkinAt ||
            mergedIdUnik != existing.idUnik;
        if (!changed) {
          unchanged++;
          continue;
        }
        await (_db.update(
          _db.guests,
        )..where((t) => t.id.equals(existing.id))).write(
          GuestsCompanion(
            nama: Value(mergedNama),
            instansi: Value(mergedInstansi),
            noMeja: Value(mergedNoMeja),
            customFields: Value(mergedCustomFields),
            kehadiran: Value(mergedKehadiran),
            checkinAt: Value(mergedCheckinAt),
            idUnik: Value(mergedIdUnik),
          ),
        );
        final merged = Guest(
          id: existing.id,
          qrPayload: existing.qrPayload,
          nama: mergedNama,
          instansi: mergedInstansi,
          noMeja: mergedNoMeja,
          kehadiran: mergedKehadiran,
          scannedAt: existing.scannedAt,
          createdAt: existing.createdAt,
          customFields: mergedCustomFields,
          idUnik: mergedIdUnik,
          checkinAt: mergedCheckinAt,
        );
        byQrPayload[merged.qrPayload] = merged;
        if (mergedIdUnik != null) byIdUnik[mergedIdUnik] = merged;
        updated++;
      }
      return MergeResult(added: added, updated: updated, unchanged: unchanged);
    });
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

  /// Returns guests whose id is in [ids] (empty list → empty result).
  Future<List<GuestModel>> getByIds(List<int> ids) async {
    if (ids.isEmpty) return [];
    final rows = await (_db.select(
      _db.guests,
    )..where((t) => t.id.isIn(ids))).get();
    return rows.map(GuestModel.fromDrift).toList();
  }

  /// Sets [kehadiran] for every guest whose id is in [ids].
  /// Returns the number of rows updated.
  Future<int> updateKehadiranForIds(List<int> ids, bool value) async {
    if (ids.isEmpty) return 0;
    return (_db.update(_db.guests)..where((t) => t.id.isIn(ids))).write(
      GuestsCompanion(kehadiran: Value(value)),
    );
  }

  Future<List<GuestModel>> getFiltered(FilterParams params) async {
    var query = _db.select(_db.guests)..orderBy([buildOrderTerm(params)]);

    final conditions = <Expression<bool> Function(Guests)>[];

    final searchQuery = params.searchQuery;
    if (searchQuery != null && searchQuery.isNotEmpty) {
      final search = searchQuery.toLowerCase();
      conditions.add(
        (g) =>
            g.nama.lower().like('%$search%') |
            g.instansi.lower().like('%$search%'),
      );
    }

    if (params.kehadiranFilter != null) {
      conditions.add((g) => g.kehadiran.equals(params.kehadiranFilter!));
    }

    final dateRangeStart = params.dateRangeStart;
    if (dateRangeStart != null) {
      final startMs = dateRangeStart.millisecondsSinceEpoch;
      conditions.add((g) => g.scannedAt.isBiggerOrEqualValue(startMs));
    }

    final dateRangeEnd = params.dateRangeEnd;
    if (dateRangeEnd != null) {
      final endMs = dateRangeEnd.millisecondsSinceEpoch;
      conditions.add((g) => g.scannedAt.isSmallerOrEqualValue(endMs));
    }

    if (params.noMejaFilter != null) {
      if (params.noMejaFilter!) {
        conditions.add((g) => g.noMeja.isNotNull() & g.noMeja.isNotValue(''));
      } else {
        conditions.add((g) => g.noMeja.isNull() | g.noMeja.equals(''));
      }
    }

    final instansiFilter = params.instansiFilter;
    if (instansiFilter != null && instansiFilter.isNotEmpty) {
      conditions.add(
        (g) => g.instansi.lower().equals(instansiFilter.toLowerCase()),
      );
    }

    if (conditions.isNotEmpty) {
      query = query
        ..where((t) => Expression.and(conditions.map((c) => c(t)).toList()));
    }

    if (params.limit != null) {
      query.limit(params.limit!, offset: params.offset);
    }

    final rows = await query.get();
    return rows.map(GuestModel.fromDrift).toList();
  }

  Future<int> countFiltered(FilterParams params) async {
    var query = _db.selectOnly(_db.guests)..addColumns([_db.guests.id.count()]);

    final conditions = <Expression<bool>>[];

    final searchQuery = params.searchQuery;
    if (searchQuery != null && searchQuery.isNotEmpty) {
      final search = searchQuery.toLowerCase();
      conditions.add(
        (_db.guests.nama).lower().like('%$search%') |
            (_db.guests.instansi).lower().like('%$search%'),
      );
    }

    if (params.kehadiranFilter != null) {
      conditions.add(_db.guests.kehadiran.equals(params.kehadiranFilter!));
    }

    final dateRangeStart = params.dateRangeStart;
    if (dateRangeStart != null) {
      final startMs = dateRangeStart.millisecondsSinceEpoch;
      conditions.add(_db.guests.scannedAt.isBiggerOrEqualValue(startMs));
    }

    final dateRangeEnd = params.dateRangeEnd;
    if (dateRangeEnd != null) {
      final endMs = dateRangeEnd.millisecondsSinceEpoch;
      conditions.add(_db.guests.scannedAt.isSmallerOrEqualValue(endMs));
    }

    if (params.noMejaFilter != null) {
      if (params.noMejaFilter!) {
        conditions.add(
          _db.guests.noMeja.isNotNull() & _db.guests.noMeja.isNotValue(''),
        );
      } else {
        conditions.add(
          _db.guests.noMeja.isNull() | _db.guests.noMeja.equals(''),
        );
      }
    }

    final instansiFilter = params.instansiFilter;
    if (instansiFilter != null && instansiFilter.isNotEmpty) {
      conditions.add(
        _db.guests.instansi.lower().equals(instansiFilter.toLowerCase()),
      );
    }

    if (conditions.isNotEmpty) {
      query = query..where(Expression.and(conditions));
    }

    final result = await query.getSingle();
    return result.read(_db.guests.id.count()) ?? 0;
  }

  /// Returns stats: total, hadir, tidak, rate, todayCount, thisWeekCount, uniqueInstansiCount
  Future<
    ({
      int total,
      int hadir,
      int tidak,
      double rate,
      int todayCount,
      int thisWeekCount,
      int uniqueInstansiCount,
    })
  >
  getStats() async {
    final totalQuery = _db.selectOnly(_db.guests)
      ..addColumns([_db.guests.id.count()]);
    final totalResult = await totalQuery.getSingle();
    final total = totalResult.read(_db.guests.id.count()) ?? 0;

    final hadirQuery = _db.selectOnly(_db.guests)
      ..addColumns([_db.guests.id.count()])
      ..where(_db.guests.kehadiran.equals(true));
    final hadirResult = await hadirQuery.getSingle();
    final hadir = hadirResult.read(_db.guests.id.count()) ?? 0;

    final tidakQuery = _db.selectOnly(_db.guests)
      ..addColumns([_db.guests.id.count()])
      ..where(_db.guests.kehadiran.equals(false));
    final tidakResult = await tidakQuery.getSingle();
    final tidak = tidakResult.read(_db.guests.id.count()) ?? 0;

    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    final startOfWeek = startOfToday.subtract(
      Duration(days: startOfToday.weekday - DateTime.monday),
    );
    final effectiveTs = CustomExpression<int>(
      'COALESCE(${_db.guests.checkinAt.name}, ${_db.guests.scannedAt.name})',
    );

    final todayQuery = _db.selectOnly(_db.guests)
      ..addColumns([_db.guests.id.count()])
      ..where(
        effectiveTs.isBiggerOrEqualValue(startOfToday.millisecondsSinceEpoch),
      );
    final todayResult = await todayQuery.getSingle();
    final todayCount = todayResult.read(_db.guests.id.count()) ?? 0;

    final thisWeekQuery = _db.selectOnly(_db.guests)
      ..addColumns([_db.guests.id.count()])
      ..where(
        effectiveTs.isBiggerOrEqualValue(startOfWeek.millisecondsSinceEpoch),
      );
    final thisWeekResult = await thisWeekQuery.getSingle();
    final thisWeekCount = thisWeekResult.read(_db.guests.id.count()) ?? 0;

    final uniqueInstansiQuery = _db.selectOnly(_db.guests)
      ..addColumns([_db.guests.instansi.count(distinct: true)])
      ..where(
        _db.guests.instansi.isNotNull() & _db.guests.instansi.isNotValue(''),
      );
    final uniqueInstansiResult = await uniqueInstansiQuery.getSingle();
    final uniqueInstansiCount =
        uniqueInstansiResult.read(_db.guests.instansi.count(distinct: true)) ??
        0;

    final rate = total > 0 ? (hadir / total) * 100 : 0.0;

    return (
      total: total,
      hadir: hadir,
      tidak: tidak,
      rate: rate,
      todayCount: todayCount,
      thisWeekCount: thisWeekCount,
      uniqueInstansiCount: uniqueInstansiCount,
    );
  }

  /// Returns distinct non-empty instansi names, ordered alphabetically.
  Future<List<String>> getDistinctInstansi() async {
    final rows =
        await (_db.selectOnly(_db.guests)
              ..addColumns([_db.guests.instansi])
              ..where(
                _db.guests.instansi.isNotNull() &
                    _db.guests.instansi.isNotValue(''),
              )
              ..groupBy([_db.guests.instansi])
              ..orderBy([OrderingTerm.asc(_db.guests.instansi.lower())]))
            .get();
    return rows
        .map((r) => r.read(_db.guests.instansi))
        .whereType<String>()
        .where((s) => s.trim().isNotEmpty)
        .toSet()
        .toList();
  }

  /// Returns guests for [instansi], ordered by nama A→Z.
  /// "Tanpa Instansi" matches rows with null/empty instansi; other values are
  /// matched case-insensitively.
  Future<List<GuestModel>> getGuestsByInstansi(String instansi) async {
    final isTanpa = instansi == 'Tanpa Instansi';
    final query = _db.select(_db.guests)
      ..where(
        (t) => isTanpa
            ? t.instansi.isNull() |
                  t.instansi.equals('') |
                  t.instansi.lower().equals('tanpa instansi')
            : t.instansi.lower().equals(instansi.toLowerCase()),
      )
      ..orderBy([(t) => OrderingTerm.asc(t.nama)]);
    final rows = await query.get();
    return rows.map(GuestModel.fromDrift).toList();
  }

  /// Returns stats grouped by instansi (company).
  /// Null/empty instansi is grouped under "Tanpa Instansi".
  Future<Map<String, ({int total, int hadir, int tidak, double rate})>>
  getStatsByInstansi() async {
    final rows = await _db.select(_db.guests).get();
    final byInstansi = <String, List<GuestModel>>{};
    for (final row in rows) {
      final instansi = row.instansi ?? 'Tanpa Instansi';
      byInstansi.putIfAbsent(instansi, () => []).add(GuestModel.fromDrift(row));
    }
    final result = <String, ({int total, int hadir, int tidak, double rate})>{};
    for (final entry in byInstansi.entries) {
      final guests = entry.value;
      final hadir = guests.where((g) => g.kehadiran == true).length;
      final tidak = guests.where((g) => g.kehadiran == false).length;
      final total = guests.length;
      final rate = total > 0 ? (hadir / total) * 100 : 0.0;
      result[entry.key] = (
        total: total,
        hadir: hadir,
        tidak: tidak,
        rate: rate,
      );
    }
    return result;
  }

  /// Returns peak hour (0-23) with most scans, or null if no data
  Future<int?> getPeakHour() async {
    final query = _db.selectOnly(_db.guests)
      ..addColumns([_db.guests.scannedAt, _db.guests.checkinAt])
      ..where(_db.guests.scannedAt.isNotNull());
    final rows = await query.get();
    if (rows.isEmpty) return null;

    final hourCounts = <int, int>{};
    for (final row in rows) {
      final effectiveMs =
          row.read(_db.guests.checkinAt) ?? row.read(_db.guests.scannedAt);
      if (effectiveMs != null) {
        final hour = DateTime.fromMillisecondsSinceEpoch(effectiveMs).hour;
        hourCounts[hour] = (hourCounts[hour] ?? 0) + 1;
      }
    }
    if (hourCounts.isEmpty) return null;
    return hourCounts.entries.reduce((a, b) => a.value > b.value ? a : b).key;
  }

  /// Returns map of hour (0-23) -> scan count for all guests.
  /// Useful for hourly timeline and peak hour analysis.
  Future<Map<int, int>> getHourlyScanCounts() async {
    final query = _db.selectOnly(_db.guests)
      ..addColumns([_db.guests.scannedAt, _db.guests.checkinAt])
      ..where(_db.guests.scannedAt.isNotNull());
    final rows = await query.get();
    final hourCounts = <int, int>{};
    for (final row in rows) {
      final effectiveMs =
          row.read(_db.guests.checkinAt) ?? row.read(_db.guests.scannedAt);
      if (effectiveMs != null) {
        final hour = DateTime.fromMillisecondsSinceEpoch(effectiveMs).hour;
        hourCounts[hour] = (hourCounts[hour] ?? 0) + 1;
      }
    }
    return hourCounts;
  }

  /// Save PIN to AppSettings
  Future<void> savePin(String pin) async {
    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: 'app_pin', value: pin),
        );
  }

  /// Get PIN from AppSettings, returns default '123456' if not set
  Future<String> getPin() async {
    final query = _db.select(_db.appSettings)
      ..where((t) => t.key.equals('app_pin'));
    final result = await query.getSingleOrNull();
    return result?.value ?? '123456';
  }

  /// Returns raw guest rows for backup (id included).
  Future<List<Guest>> getAllGuestRows() async {
    final rows = await _db.select(_db.guests).get();
    return rows;
  }

  /// Returns raw settings rows for backup.
  Future<List<AppSetting>> getAllSettingRows() async {
    final rows = await _db.select(_db.appSettings).get();
    return rows;
  }

  /// Saves key/value in AppSettings.
  Future<void> setSetting(String key, String value) async {
    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion(
            key: Value<String>(key),
            value: Value<String>(value),
          ),
        );
  }

  /// Returns stored value for key, or null when absent.
  Future<String?> getSetting(String key) async {
    final query = _db.select(_db.appSettings)..where((t) => t.key.equals(key));
    final result = await query.getSingleOrNull();
    return result?.value;
  }

  /// Atomically replaces all guests and settings with [payload] data.
  /// Validation must happen before calling this (parseBackupJson).
  Future<void> restoreFromBackup(BackupPayload payload) async {
    await _db.transaction(() async {
      await _db.delete(_db.guests).go();
      await _db.delete(_db.appSettings).go();

      for (final s in payload.settings) {
        await _db
            .into(_db.appSettings)
            .insert(
              AppSettingsCompanion(
                key: Value<String>(s.key),
                value: Value<String>(s.value),
              ),
            );
      }

      for (final g in payload.guests) {
        await _db
            .into(_db.guests)
            .insert(
              GuestsCompanion.insert(
                qrPayload: g.qrPayload,
                nama: g.nama,
                instansi: Value<String?>(g.instansi),
                noMeja: Value<String?>(g.noMeja),
                kehadiran: Value<bool?>(g.kehadiran),
                idUnik: Value<String?>(g.idUnik),
                checkinAt: Value<int?>(g.checkinAt),
                scannedAt: g.scannedAt,
                createdAt: g.createdAt,
                customFields: Value<String>(g.customFields),
              ),
            );
      }
    });
  }
}
