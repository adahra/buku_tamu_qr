import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/printing/fake_printer_transport.dart';
import 'package:hadir/core/printing/print_service.dart';
import 'package:hadir/core/printing/printer_transport.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/domain/models/guest.dart';
import 'package:hadir/domain/models/qr_payload.dart';
import 'package:hadir/presentation/screens/guest_detail_screen.dart';
import 'package:intl/date_symbol_data_local.dart';

const PrinterDevice kDevice = PrinterDevice(
  id: 'AA:BB:CC',
  name: 'TM-m30',
  kind: PrinterKind.bluetooth,
);

GuestModel guest() {
  final DateTime when = DateTime(2026, 12, 15, 9, 30);
  return GuestModel(
    id: 1,
    qrPayload: QrPayload(id: 'g1', nama: 'Budi', noMeja: 'A1').toJson(),
    nama: 'Budi',
    noMeja: 'A1',
    scannedAt: when,
    createdAt: when,
  );
}

void main() {
  // Layar detail memakai DateFormat locale id_ID; main.dart melakukannya di
  // produksi, test harus menyiapkan sendiri.
  setUpAll(() => initializeDateFormatting('id_ID', null));

  FakePrinterTransport transport() =>
      FakePrinterTransport(devices: const <PrinterDevice>[kDevice]);

  Future<void> pump(
    WidgetTester tester, {
    required PrinterDevice? device,
    FakePrinterTransport? fake,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          printerSettingsProvider.overrideWith(
            (ref) async => (device: device, paper: PaperWidth.mm58),
          ),
          printServiceProvider.overrideWithValue(
            PrintService(
              transports: <PrinterTransport>[fake ?? transport()],
              buildBadgeBytes: (g, c, p, n) async =>
                  Uint8List.fromList(<int>[1, 2, 3]),
            ),
          ),
        ],
        child: MaterialApp(home: GuestDetailScreen(guest: guest())),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('tap ikon cetak mengirim badge dan menampilkan snackbar', (
    tester,
  ) async {
    final FakePrinterTransport fake = transport();
    await pump(tester, device: kDevice, fake: fake);

    await tester.tap(find.byIcon(Icons.print));
    await tester.pumpAndSettle();

    expect(fake.writes.single, <int>[1, 2, 3]);
    expect(find.text('Badge terkirim ke printer'), findsOneWidget);
  });

  testWidgets('gagal cetak menampilkan pesan dari hasil', (tester) async {
    final FakePrinterTransport fake = FakePrinterTransport(
      devices: const <PrinterDevice>[kDevice],
      failOnWrite: true,
    );
    await pump(tester, device: kDevice, fake: fake);

    await tester.tap(find.byIcon(Icons.print));
    await tester.pumpAndSettle();

    expect(find.textContaining('Gagal mengirim ke printer'), findsOneWidget);
  });

  testWidgets('printer belum dipilih: tidak memanggil service', (tester) async {
    final FakePrinterTransport fake = transport();
    await pump(tester, device: null, fake: fake);

    await tester.tap(find.byIcon(Icons.print));
    await tester.pumpAndSettle();

    expect(fake.writes, isEmpty);
    expect(
      find.text('Pilih printer dulu di Pengaturan Printer'),
      findsOneWidget,
    );
  });
}
