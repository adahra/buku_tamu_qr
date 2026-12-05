import 'package:csv/csv.dart';
import 'package:intl/intl.dart';
import 'package:hadir/domain/models/guest.dart';

/// Encodes a list of [GuestModel] into a CSV string with header row.
String exportGuestsToCsv(List<GuestModel> guests) {
  final dateFormat = DateFormat('yyyy-MM-dd HH:mm:ss');
  const headers = ['id', 'nama', 'instansi', 'no_meja', 'scanned_at'];
  final rows = guests.map(
    (g) => [
      g.id.toString(),
      g.nama,
      g.instansi ?? '',
      g.noMeja ?? '',
      dateFormat.format(g.scannedAt),
    ],
  );

  final csv = Csv(fieldDelimiter: ',', lineDelimiter: '\n');
  return csv.encode([headers, ...rows]);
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
