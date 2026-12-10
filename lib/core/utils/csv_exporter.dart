import 'package:csv/csv.dart';
import 'package:intl/intl.dart';
import 'package:hadir/domain/models/guest.dart';

/// Encodes a list of [GuestModel] into a CSV string with header row.
/// `scanned_at` memakai ISO 8601 dan `kehadiran` memakai `ya`/`tidak`.
String exportGuestsToCsv(List<GuestModel> guests) {
  const headers = [
    'id',
    'id_unik',
    'nama',
    'instansi',
    'no_meja',
    'kehadiran',
    'scanned_at',
  ];
  final rows = guests.map(
    (g) => [
      g.id.toString(),
      g.idUnik ?? '',
      g.nama,
      g.instansi ?? '',
      g.noMeja ?? '',
      g.kehadiran == null ? '' : (g.kehadiran! ? 'ya' : 'tidak'),
      g.scannedAt.toIso8601String(),
    ],
  );

  final csv = Csv(fieldDelimiter: ',', lineDelimiter: '\n');
  return csv.encode([headers, ...rows]);
}

/// Encodes a complete final report CSV including event metadata,
/// summary statistics, hourly timeline, instansi breakdown, and guest list.
String exportFinalReportCsv({
  required String eventName,
  required String eventDate,
  required String eventLocation,
  required ({
    int total,
    int hadir,
    int tidak,
    double rate,
    int? peakHour,
    int todayCount,
    int thisWeekCount,
    int uniqueInstansiCount,
  })
  stats,
  required Map<String, ({int total, int hadir, int tidak, double rate})>
  instansiStats,
  required Map<int, int> hourlyCounts,
  required List<GuestModel> guests,
}) {
  final dateFormat = DateFormat('yyyy-MM-dd HH:mm:ss');

  final header = <List<String>>[
    ['Laporan Kehadiran'],
    ['Nama Acara', eventName],
    ['Tanggal', eventDate],
    ['Lokasi/Catatan', eventLocation],
    [],
    ['Ringkasan'],
    ['Total Tamu', stats.total.toString()],
    ['Hadir', stats.hadir.toString()],
    ['Tidak Hadir', stats.tidak.toString()],
    ['Rate Kehadiran (%)', stats.rate.toStringAsFixed(1)],
    [],
    ['Timeline Kedatangan per Jam'],
    ['Jam', 'Jumlah Scan'],
  ];

  final hours = hourlyCounts.keys.toList()..sort();
  for (final h in hours) {
    header.add(['${h.toString().padLeft(2, '0')}:00', '${hourlyCounts[h]}']);
  }
  header.add(['Total', '${hourlyCounts.values.fold<int>(0, (a, b) => a + b)}']);
  header.add([]);

  header.add(['Kehadiran per Instansi']);
  header.add(['Instansi', 'Total', 'Hadir', 'Tidak Hadir', 'Rate (%)']);
  final instansiEntries = instansiStats.entries.toList()
    ..sort((a, b) => b.value.total.compareTo(a.value.total));
  for (final e in instansiEntries) {
    header.add([
      e.key,
      e.value.total.toString(),
      e.value.hadir.toString(),
      e.value.tidak.toString(),
      e.value.rate.toStringAsFixed(2),
    ]);
  }
  header.add([]);

  header.add(['Daftar Tamu']);
  header.add(['ID', 'Nama', 'Instansi', 'No Meja', 'Waktu Scan']);
  for (final g in guests) {
    header.add([
      g.id.toString(),
      g.nama,
      g.instansi ?? '',
      g.noMeja ?? '',
      dateFormat.format(g.scannedAt),
    ]);
  }

  final csv = Csv(fieldDelimiter: ',', lineDelimiter: '\n');
  return csv.encode(header);
}

/// Encodes instansi statistics into a CSV string with header row.
String exportStatsToCsv(
  Map<String, ({int total, int hadir, int tidak, double rate})> instansiStats,
) {
  const headers = [
    'instansi',
    'total',
    'hadir',
    'tidak_hadir',
    'rate_kehadiran_pct',
  ];
  final entries = instansiStats.entries.toList()
    ..sort((a, b) => b.value.total.compareTo(a.value.total));
  final rows = entries.map(
    (e) => [
      e.key,
      e.value.total.toString(),
      e.value.hadir.toString(),
      e.value.tidak.toString(),
      e.value.rate.toStringAsFixed(2),
    ],
  );

  final csv = Csv(fieldDelimiter: ',', lineDelimiter: '\n');
  return csv.encode([headers, ...rows]);
}
