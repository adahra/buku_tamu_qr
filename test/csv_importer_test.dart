import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/utils/csv_importer.dart';

void main() {
  group('parseGuestCsv', () {
    test('mem-parsing CSV lengkap dengan id_unik dan kehadiran', () {
      const csv =
          'id,id_unik,nama,instansi,no_meja,kehadiran,scanned_at\n'
          'TAMU-1,uuid-1,Budi,PT ABC,5,ya,2026-11-30T10:30:00.000\n'
          'TAMU-2,uuid-2,Siti,,,tidak,2026-11-30T10:31:00.000\n';

      final result = parseGuestCsv(csv);

      expect(result.errors, isEmpty);
      expect(result.duplicates, 0);
      expect(result.payloads.length, 2);
      expect(result.payloads.first.id, 'TAMU-1');
      expect(result.payloads.first.idUnik, 'uuid-1');
      expect(result.payloads.first.kehadiran, isTrue);
      expect(result.payloads.last.kehadiran, isFalse);
    });

    test(
      'format lama tanpa kehadiran -> kehadiran false, idUnik fallback id',
      () {
        const csv = 'id,nama,instansi\nTAMU-1,Budi,PT ABC\n';

        final result = parseGuestCsv(csv);

        expect(result.payloads.single.idUnik, 'TAMU-1');
        expect(result.payloads.single.kehadiran, isFalse);
      },
    );

    test('header wajib hilang menghasilkan error', () {
      final result = parseGuestCsv('id,instansi\n1,PT ABC\n');

      expect(result.payloads, isEmpty);
      expect(result.errors.single, contains('Header wajib hilang'));
    });

    test('duplikat berdasarkan idUnik atau payload dilewati', () {
      const csv =
          'id,id_unik,nama\n'
          'TAMU-1,uuid-1,Budi\n'
          'TAMU-1,uuid-1,Budi lagi\n'
          'TAMU-2,uuid-1,Orang lain\n';

      final result = parseGuestCsv(csv);

      expect(result.payloads.length, 1);
      expect(result.duplicates, 2);
    });

    test('baris dengan kehadiran tidak valid dilewati dengan error', () {
      const csv = 'id,nama,kehadiran\nTAMU-1,Budi,mungkin\n';

      final result = parseGuestCsv(csv);

      expect(result.payloads, isEmpty);
      expect(result.errors.single, contains('tidak valid'));
    });

    test('baris kosong diabaikan', () {
      const csv = 'id,nama\nTAMU-1,Budi\n,\n\n';

      final result = parseGuestCsv(csv);

      expect(result.payloads.length, 1);
      expect(result.errors, isEmpty);
    });
  });
}
