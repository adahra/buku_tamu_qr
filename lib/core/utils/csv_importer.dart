import 'package:csv/csv.dart';
import 'package:hadir/domain/models/qr_payload.dart';

/// Hasil parsing CSV import tamu.
typedef CsvImportResult = ({
  List<QrPayload> payloads,
  List<String> errors,
  int duplicates,
});

/// Mem-parsing CSV tamu.
///
/// Header wajib: `id` dan `nama` (case-insensitive).
/// Kolom opsional: `id_unik`/`idunik`, `instansi`, `noMeja`/`no_meja`,
/// `kehadiran`.
///
/// Baris dengan `idUnik` atau payload yang sama dengan baris sebelumnya
/// dilewati dan dihitung sebagai [duplicates].
CsvImportResult parseGuestCsv(String csvString) {
  final errors = <String>[];
  final payloads = <QrPayload>[];
  final seenKeys = <String>{};
  var duplicates = 0;

  try {
    final rows = Csv(fieldDelimiter: ',', lineDelimiter: '\n').decode(csvString);

    if (rows.isEmpty) {
      return (payloads: payloads, errors: ['CSV kosong'], duplicates: 0);
    }

    String cell(List<dynamic> row, int index) {
      if (index < 0 || index >= row.length) return '';
      return row[index]?.toString().replaceAll('\ufeff', '').trim() ?? '';
    }

    final headers = rows.first
        .map((e) => e.toString().replaceAll('\ufeff', '').trim().toLowerCase())
        .toList();
    const requiredHeaders = ['id', 'nama'];
    final missingHeaders = requiredHeaders
        .where((h) => !headers.contains(h))
        .toList();

    if (missingHeaders.isNotEmpty) {
      return (
        payloads: payloads,
        errors: ['Header wajib hilang: ${missingHeaders.join(", ")}'],
        duplicates: 0,
      );
    }

    final idIndex = headers.indexOf('id');
    final namaIndex = headers.indexOf('nama');
    final idUnikIndex = headers.contains('id_unik')
        ? headers.indexOf('id_unik')
        : headers.indexOf('idunik');
    final instansiIndex = headers.indexOf('instansi');
    final noMejaIndex = headers.contains('no_meja')
        ? headers.indexOf('no_meja')
        : headers.indexOf('nomeja');
    final kehadiranIndex = headers.indexOf('kehadiran');

    for (int i = 1; i < rows.length; i++) {
      final row = rows[i];
      if (row.every((c) => (c?.toString().trim() ?? '').isEmpty)) continue;

      final id = cell(row, idIndex);
      if (id.isEmpty) {
        errors.add('Baris ${i + 1}: ID kosong');
        continue;
      }

      final nama = cell(row, namaIndex);
      if (nama.isEmpty) {
        errors.add('Baris ${i + 1} (ID: $id): Nama kosong');
        continue;
      }

      final instansi = cell(row, instansiIndex);
      final noMeja = cell(row, noMejaIndex);
      final kehadiranRaw = cell(row, kehadiranIndex);

      bool? kehadiran;
      if (kehadiranRaw.isNotEmpty) {
        final val = kehadiranRaw.toLowerCase();
        if (val == 'ya' || val == 'true' || val == '1' || val == 'yes') {
          kehadiran = true;
        } else if (val == 'tidak' ||
            val == 'false' ||
            val == '0' ||
            val == 'no') {
          kehadiran = false;
        } else {
          errors.add(
            'Baris ${i + 1} (ID: $id): Nilai kehadiran tidak valid ($kehadiranRaw)',
          );
          continue;
        }
      }

      final idUnikRaw = cell(row, idUnikIndex);
      final payload = QrPayload(
        id: id,
        idUnik: idUnikRaw.isEmpty ? id : idUnikRaw,
        nama: nama,
        instansi: instansi.isEmpty ? null : instansi,
        noMeja: noMeja.isEmpty ? null : noMeja,
        kehadiran: kehadiran ?? false,
      );

      // Lewati duplikat di dalam file: idUnik sama atau payload sama.
      final keys = {
        'idUnik:${payload.idUnik}',
        'payload:${payload.toJson()}',
      };
      if (keys.any(seenKeys.contains)) {
        duplicates++;
        continue;
      }
      seenKeys.addAll(keys);
      payloads.add(payload);
    }
  } catch (e) {
    errors.add('Error parsing CSV: $e');
  }

  return (payloads: payloads, errors: errors, duplicates: duplicates);
}
