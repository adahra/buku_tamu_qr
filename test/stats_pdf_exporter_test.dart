import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/utils/stats_pdf_exporter.dart';
import 'package:hadir/domain/models/guest.dart';

void main() {
  group('buildFinalReportPdf', () {
    test('menghasilkan PDF valid dengan data lengkap', () async {
      final guests = [
        GuestModel(
          id: 1,
          qrPayload: '{"id":"A","nama":"Tamu A"}',
          nama: 'Tamu A',
          instansi: 'Perusahaan X',
          noMeja: '1',
          kehadiran: true,
          scannedAt: DateTime(2026, 12, 10, 9, 30),
          createdAt: DateTime(2026, 12, 10, 9, 30),
        ),
        GuestModel(
          id: 2,
          qrPayload: '{"id":"B","nama":"Tamu B"}',
          nama: 'Tamu B',
          instansi: null,
          noMeja: null,
          kehadiran: false,
          scannedAt: DateTime(2026, 12, 10, 10, 0),
          createdAt: DateTime(2026, 12, 10, 10, 0),
        ),
      ];

      final bytes = await buildFinalReportPdf(
        eventName: 'Acara Test',
        eventDate: '2026-12-10',
        eventLocation: 'Tempat Test',
        stats: (
          total: 2,
          hadir: 1,
          tidak: 1,
          rate: 50.0,
          peakHour: 10,
          todayCount: 2,
          thisWeekCount: 2,
          uniqueInstansiCount: 1,
        ),
        instansiStats: {
          'Perusahaan X': (total: 1, hadir: 1, tidak: 0, rate: 100.0),
          'Tanpa Instansi': (total: 1, hadir: 0, tidak: 1, rate: 0.0),
        },
        hourlyCounts: {9: 1, 10: 1},
        guests: guests,
      );

      expect(bytes, isNotEmpty);
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });

    test('menghasilkan PDF valid dengan daftar tamu kosong', () async {
      final bytes = await buildFinalReportPdf(
        eventName: 'Acara Kosong',
        eventDate: '2026-12-10',
        eventLocation: '',
        stats: (
          total: 0,
          hadir: 0,
          tidak: 0,
          rate: 0.0,
          peakHour: null,
          todayCount: 0,
          thisWeekCount: 0,
          uniqueInstansiCount: 0,
        ),
        instansiStats: {},
        hourlyCounts: {},
        guests: [],
      );

      expect(bytes, isNotEmpty);
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });

    test('menangani eventName kosong', () async {
      final guests = [
        GuestModel(
          id: 1,
          qrPayload: '{"id":"A","nama":"Tamu A"}',
          nama: 'Tamu A',
          instansi: null,
          noMeja: null,
          kehadiran: null,
          scannedAt: DateTime(2026, 12, 10, 9, 30),
          createdAt: DateTime(2026, 12, 10, 9, 30),
        ),
      ];

      final bytes = await buildFinalReportPdf(
        eventName: '',
        eventDate: '',
        eventLocation: '',
        stats: (
          total: 1,
          hadir: 0,
          tidak: 0,
          rate: 0.0,
          peakHour: null,
          todayCount: 0,
          thisWeekCount: 0,
          uniqueInstansiCount: 0,
        ),
        instansiStats: {},
        hourlyCounts: {},
        guests: guests,
      );

      expect(bytes, isNotEmpty);
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });
  });
}
