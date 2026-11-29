import 'package:csv/csv.dart';
import 'package:intl/intl.dart';
import 'package:registrasi_tamu/domain/models/guest.dart';

/// Encodes a list of [GuestModel] into a CSV string with header row.
String exportGuestsToCsv(List<GuestModel> guests) {
  final dateFormat = DateFormat('yyyy-MM-dd HH:mm:ss');
  const headers = ['id', 'nama', 'instansi', 'no_meja', 'scanned_at'];
  final rows = guests.map((g) => [
        g.id.toString(),
        g.nama,
        g.instansi ?? '',
        g.noMeja ?? '',
        dateFormat.format(g.scannedAt),
      ]);

  final csv = Csv(fieldDelimiter: ',', lineDelimiter: '\n');
  return csv.encode([headers, ...rows]);
}
