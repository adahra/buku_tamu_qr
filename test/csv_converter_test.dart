import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/utils/csv_converter.dart';
import 'package:hadir/core/utils/csv_exporter.dart';
import 'package:hadir/core/utils/csv_importer.dart';
import 'package:hadir/domain/models/guest.dart';

const _seating = [
  ['MEJA 1', '', '', '', 'MEJA 2', '', '', ''],
  ['1', 'RINA SUSILOWATI', 'COMPUTA', '', '1', 'ANDREW SUTJIPTA', 'OWNER', ''],
  ['2', 'SEPTAMIA SOFIA', 'TOV', '', '', '', '', ''],
  ['', '', '', '', '', '', '', ''],
  ['MEJA 12', '', '', ''],
  ['1', 'NOLAN', 'OWNER', ''],
];

void main() {
  group('detect', () {
    test('mengenali format seating', () {
      expect(CsvConverter.detect(_seating), CsvFormat.seating);
    });

    test('format lain dianggap generik', () {
      expect(
        CsvConverter.detect([
          ['id', 'nama'],
          ['1', 'Budi'],
        ]),
        CsvFormat.generic,
      );
    });

    test('keluaran exportGuestsToCsv tidak dianggap seating', () {
      final now = DateTime(2026, 12, 15);
      final csv = exportGuestsToCsv([
        GuestModel(
          id: 1,
          qrPayload: '{"id":"MEJA1L1"}',
          nama: 'Rina',
          instansi: 'COMPUTA',
          noMeja: 'MEJA 1',
          kehadiran: false,
          idUnik: 'MEJA1L1',
          scannedAt: now,
          createdAt: now,
        ),
      ]);
      final rows = CsvConverter.decode(csv);
      expect(CsvConverter.detect(rows), CsvFormat.generic);
      expect(CsvConverter.convertSeating(rows), [CsvConverter.headerRow]);
    });
  });

  group('convertSeating', () {
    test('menghasilkan header keluaran impor', () {
      final out = CsvConverter.convertSeating(_seating);
      expect(out.first, ['id', 'nama', 'instansi', 'noMeja', 'kehadiran']);
    });

    test('memetakan id, nama, instansi, meja, kehadiran', () {
      final out = CsvConverter.convertSeating(_seating);
      expect(out[1], [
        'MEJA1L1',
        'RINA SUSILOWATI',
        'COMPUTA',
        'MEJA 1',
        'Tidak',
      ]);
      expect(out[2], [
        'MEJA2L1',
        'ANDREW SUTJIPTA',
        'OWNER',
        'MEJA 2',
        'Tidak',
      ]);
      expect(out[3], ['MEJA1L2', 'SEPTAMIA SOFIA', 'TOV', 'MEJA 1', 'Tidak']);
    });

    test(
      'baris kosong memutus blok, header MEJA berikutnya mulai blok baru',
      () {
        final out = CsvConverter.convertSeating(_seating);
        expect(out.length, 5);
        expect(out[4], ['MEJA12M1', 'NOLAN', 'OWNER', 'MEJA 12', 'Tidak']);
      },
    );

    test('sel tanpa no urut atau nama dilewati', () {
      final out = CsvConverter.convertSeating([
        ['MEJA 3', '', '', '', 'MEJA 4'],
        ['1', 'ADA', 'X', '', 'X', 'NOMOR RUSAK', 'Y'],
        ['', '', '', '', '5', '', 'Y'],
      ]);
      expect(out.length, 2);
      expect(out[1][0], 'MEJA3L1');
    });

    test('nomor meja non-angka tidak memutus blok', () {
      final out = CsvConverter.convertSeating([
        ['MEJA 5', '', '', '', 'MEJA 6'],
        ['1', 'SATU', 'X', '', 'MEJA RUSAK', '', 'Y'],
        ['2', 'DUA', 'X', '', '2', 'NAMA2', 'Y'],
      ]);
      expect(out.map((row) => row[0]), ['id', 'MEJA5L1', 'MEJA5L2', 'MEJA6L2']);
    });
  });

  group('positionForMeja', () {
    test('L untuk meja 1-10, M 11-20, R di atas 20', () {
      expect(CsvConverter.positionForMeja(1), 'L');
      expect(CsvConverter.positionForMeja(10), 'L');
      expect(CsvConverter.positionForMeja(11), 'M');
      expect(CsvConverter.positionForMeja(20), 'M');
      expect(CsvConverter.positionForMeja(21), 'R');
    });
  });

  group('convertGeneric', () {
    test('memetakan kolom dan membuat id berurutan', () {
      final out = CsvConverter.convertGeneric([
        ['nama', 'instansi', 'noMeja'],
        ['Budi', 'PT ABC', 'A1'],
        ['Siti', '', ''],
        ['', 'kosong', ''],
      ], const ColumnMapping(nama: 0, instansi: 1, noMeja: 2));
      expect(out.first, ['id', 'nama', 'instansi', 'noMeja', 'kehadiran']);
      expect(out[1], ['TAMU-001', 'Budi', 'PT ABC', 'A1', '']);
      expect(out[2], ['TAMU-002', 'Siti', '', '', '']);
      expect(out.length, 3);
    });

    test('prefix id bisa diubah', () {
      final out = CsvConverter.convertGeneric([
        ['nama'],
        ['Budi'],
      ], const ColumnMapping(nama: 0, idPrefix: 'ACARA-'));
      expect(out[1][0], 'ACARA-001');
    });
  });

  group('kontrak impor', () {
    test('keluaran seating bisa diimpor parseGuestCsv tanpa error', () {
      final parsed = parseGuestCsv(
        CsvConverter.encode(
          CsvConverter.convertSeating(
            CsvConverter.decode('MEJA 1,,,,\r\n1,RINA,COMPUTA,\r\n'),
          ),
        ),
      );
      expect(parsed.errors, isEmpty);
      expect(parsed.payloads.single.noMeja, 'MEJA 1');
      expect(parsed.payloads.single.kehadiran, isFalse);
    });

    test('CSV generik dengan nilai MEJA di kolom bebas tetap generik', () {
      expect(
        CsvConverter.detect(
          CsvConverter.decode('id,nama,noMeja\r\n1,Budi,MEJA 5\r\n'),
        ),
        CsvFormat.generic,
      );
    });
  });
}
