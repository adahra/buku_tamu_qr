import 'package:csv/csv.dart';

/// Format berkas CSV sumber.
enum CsvFormat { seating, generic }

/// Pemetaan kolom sumber untuk [CsvFormat.generic].
class ColumnMapping {
  const ColumnMapping({
    required this.nama,
    this.instansi,
    this.noMeja,
    this.kehadiran,
    this.idPrefix = 'TAMU-',
  });

  final int nama;
  final int? instansi;
  final int? noMeja;
  final int? kehadiran;
  final String idPrefix;
}

/// Pengubah CSV sumber (tempat duduk atau generik) menjadi CSV impor Hadir.
///
/// Kontrak keluaran (dipakai layar Alat dan `parseGuestCsv`):
/// - header `id,nama,instansi,noMeja,kehadiran`;
/// - [convertSeating]: `id = MEJA{meja}{L|M|R}{noUrut}`, `noMeja = 'MEJA <n>'`,
///   `kehadiran = 'Tidak'`;
/// - [convertGeneric]: baris pertama sumber dianggap header, `id = <prefix>NNN`.
///
/// Port perilaku dari `tool/convert_seating_to_import.dart`.
class CsvConverter {
  static const headerRow = ['id', 'nama', 'instansi', 'noMeja', 'kehadiran'];
  static const cellsPerMeja = 4;

  static final _csv = Csv(lineDelimiter: '\n');

  static List<List<String>> decode(String content) {
    final rows = _csv.decode(content);
    return [
      for (final row in rows)
        [for (final cell in row) cell?.toString().trim() ?? ''],
    ];
  }

  static String encode(List<List<String>> rows) => _csv.encode(rows);

  /// Seating bila [convertSeating] benar-benar menghasilkan data.
  static CsvFormat detect(List<List<String>> rows) =>
      convertSeating(rows).length > 1 ? CsvFormat.seating : CsvFormat.generic;

  static List<List<String>> convertSeating(List<List<String>> rows) {
    final out = <List<String>>[headerRow];

    for (var i = 0; i < rows.length; i++) {
      final row = rows[i];
      final mejas = <int>[];
      for (var j = 0; j < row.length; j += cellsPerMeja) {
        final meja = _mejaOf(row[j]);
        if (meja != null) mejas.add(meja);
      }
      if (mejas.isEmpty) continue;

      var dataRow = i + 1;
      while (dataRow < rows.length) {
        final drow = rows[dataRow];
        if (drow.isEmpty || drow.every((cell) => cell.isEmpty)) break;
        if (_mejaOf(drow.first) != null) break;

        for (var m = 0; m < mejas.length; m++) {
          final base = m * cellsPerMeja;
          if (base + 2 >= drow.length) continue;

          final rowNum = int.tryParse(drow[base]);
          final nama = drow[base + 1];
          if (rowNum == null || nama.isEmpty) continue;

          final meja = mejas[m];
          out.add([
            'MEJA$meja${positionForMeja(meja)}$rowNum',
            nama,
            drow[base + 2],
            'MEJA $meja',
            'Tidak',
          ]);
        }
        dataRow++;
      }
    }

    return out;
  }

  static List<List<String>> convertGeneric(
    List<List<String>> rows,
    ColumnMapping mapping,
  ) {
    final out = <List<String>>[headerRow];
    if (rows.isEmpty) return out;

    var counter = 0;
    for (final row in rows.skip(1)) {
      final nama = _cell(row, mapping.nama);
      if (nama.isEmpty) continue;
      counter++;
      out.add([
        '${mapping.idPrefix}${counter.toString().padLeft(3, '0')}',
        nama,
        _cell(row, mapping.instansi),
        _cell(row, mapping.noMeja),
        _cell(row, mapping.kehadiran),
      ]);
    }
    return out;
  }

  /// L untuk meja 1-10, M 11-20, R di atas 20.
  static String positionForMeja(int meja) {
    if (meja <= 10) return 'L';
    if (meja <= 20) return 'M';
    return 'R';
  }

  static String _cell(List<String> row, int? index) {
    if (index == null || index < 0 || index >= row.length) return '';
    return row[index];
  }

  static int? _mejaOf(String cell) {
    if (!cell.startsWith('MEJA ')) return null;
    return int.tryParse(cell.substring(5).trim());
  }
}
