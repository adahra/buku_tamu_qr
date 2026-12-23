import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/core/printing/fake_printer_transport.dart';
import 'package:hadir/core/printing/printer_settings.dart';
import 'package:hadir/core/printing/printer_transport.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/data/database/app_database.dart';
import 'package:hadir/data/repositories/guest_repository.dart';
import 'package:hadir/presentation/screens/printer_settings_screen.dart';

const PrinterDevice kDevice = PrinterDevice(
  id: '00:11:22:33:44:55',
  name: 'TM-m30',
  kind: PrinterKind.bluetooth,
);

void main() {
  late AppDatabase database;
  late FakePrinterTransport transport;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    transport = FakePrinterTransport(devices: const <PrinterDevice>[kDevice]);
  });

  tearDown(() async {
    await database.close();
  });

  Future<void> pumpScreen(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          printerTransportsProvider.overrideWithValue(<PrinterTransport>[
            transport,
          ]),
        ],
        child: const MaterialApp(home: PrinterSettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('menampilkan printer hasil discover', (tester) async {
    await pumpScreen(tester);

    expect(find.text('TM-m30'), findsOneWidget);
    expect(find.text('00:11:22:33:44:55'), findsOneWidget);
  });

  testWidgets('memilih printer menyimpan ke AppSettings', (tester) async {
    await pumpScreen(tester);

    await tester.tap(find.text('TM-m30'));
    await tester.pumpAndSettle();

    final String? stored = await GuestRepository(database)
        .getSetting(kPrinterDeviceKey);
    expect(parsePrinterDevice(stored)?.id, kDevice.id);
  });

  testWidgets('memilih 80 mm menyimpan printer_paper', (tester) async {
    await pumpScreen(tester);

    await tester.tap(find.text('80 mm'));
    await tester.pumpAndSettle();

    final String? stored = await GuestRepository(database)
        .getSetting(kPrinterPaperKey);
    expect(parsePaperWidth(stored), PaperWidth.mm80);
  });

  testWidgets('tanpa printer terpasang menampilkan petunjuk', (tester) async {
    transport = FakePrinterTransport();
    await pumpScreen(tester);

    expect(find.textContaining('Belum ada printer Bluetooth'), findsWidgets);
  });

  testWidgets('tombol cetak uji tanpa printer meminta pilih printer dulu', (
    tester,
  ) async {
    await pumpScreen(tester);

    await tester.tap(find.text('Cetak Halaman Uji'));
    await tester.pumpAndSettle();

    expect(
      find.text('Pilih printer dulu di Pengaturan Printer'),
      findsOneWidget,
    );
  });
}
