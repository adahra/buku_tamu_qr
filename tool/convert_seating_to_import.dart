import 'dart:io';

import 'package:csv/csv.dart';

const source = 'TUTUP TAHUN 2026_2027 - List Tempat Duduk A.csv';
const output = 'import_ready.csv';

final _csv = Csv();

String _positionForMeja(int meja) {
  if (meja <= 10) return 'L';
  if (meja <= 20) return 'M';
  return 'R';
}

List<List<dynamic>> _parseRows(File file) {
  final input = file.readAsStringSync();
  return _csv.decode(input);
}

void main() {
  final sourceFile = File(source);
  if (!sourceFile.existsSync()) {
    stderr.writeln('Source file not found: $source');
    exit(1);
  }

  final rows = _parseRows(sourceFile);
  final outputRows = <List<dynamic>>[
    ['id', 'nama', 'instansi', 'noMeja', 'kehadiran'],
  ];

  int blockStart = 0;
  for (int i = 0; i < rows.length; i++) {
    final row = rows[i];
    if (row.isEmpty) continue;

    final firstCell = row[0]?.toString().trim() ?? '';
    if (!firstCell.startsWith('MEJA')) continue;

    // Extract meja numbers from header line (cells at positions 0, 4, 8, 12...)
    final mejas = <int>[];
    for (int j = 0; j < row.length; j += 4) {
      final cell = row[j]?.toString().trim() ?? '';
      final mejaNum = int.tryParse(cell.replaceAll('MEJA ', '').trim());
      if (mejaNum != null) mejas.add(mejaNum);
    }
    if (mejas.isEmpty) continue;

    // Read data rows until empty line or next meja header
    int dataRow = i + 1;
    while (dataRow < rows.length) {
      final drow = rows[dataRow];
      if (drow.isEmpty) break;
      final dFirst = drow[0]?.toString().trim() ?? '';
      if (dFirst.startsWith('MEJA')) break;

      // Each meja entry occupies 4 cells: rowNum, nama, instansi, empty
      for (int m = 0; m < mejas.length; m++) {
        final base = m * 4;
        if (base + 2 >= drow.length) continue;
        final rowNumCell = drow[base]?.toString().trim() ?? '';
        final name = (drow[base + 1]?.toString().trim() ?? '');
        final instansi = (drow[base + 2]?.toString().trim() ?? '');
        if (rowNumCell.isEmpty || name.isEmpty) continue;

        final rowNum = int.tryParse(rowNumCell);
        if (rowNum == null) continue;

        final meja = mejas[m];
        final position = _positionForMeja(meja);
        final id = 'MEJA${meja}$position${rowNum}';
        outputRows.add([id, name, instansi, 'MEJA $meja', 'Tidak']);
      }
      dataRow++;
    }
    blockStart = dataRow;
  }

  final sink = File(output).openWrite();
  sink.write(_csv.encode(outputRows));
  sink.close();

  print('Converted ${outputRows.length - 1} entries to $output');
}
